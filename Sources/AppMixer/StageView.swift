import SwiftUI

/// 配置画面（ステージ）。頭を真上から見た図の上に、アプリのアイコンを置く。
///
/// 頭に近いほど大きく、外周で 0%。頭から見た向きが、そのアプリの音が
/// 聞こえてくる方向になる（上が正面）。一覧のスライダーと同じ音量を別の
/// 見せ方で動かしているだけで、位置と値の対応は Stage が持つ。
///
/// 目盛りや方角の文字は置かない。正面は頭の印の鼻先で示し、値は触っている
/// アプリのぶんだけを下の 1 行に出す。
struct StageView: View {

    @ObservedObject var model: MixerModel
    let apps: [MixerModel.DisplayApp]

    /// カーソルが乗っているアプリ。
    @State private var hoveredID: String?
    /// 掴んでいるアプリと、掴んだときの位置。移動量をここに足す。
    @State private var held: Held?
    /// 最後に触ったアプリ。手を離したあとも、下の 1 行に値を出しておく。
    @State private var lastTouchedID: String?

    private struct Held: Equatable {
        let id: String
        let start: CGPoint
    }

    /// 図の一辺と、外周の半径（pt）。
    private static let side: CGFloat = 300
    private static let radius: CGFloat = 128
    private static let iconSize: CGFloat = 34
    /// 重なったアイコンをずらす間隔（外周を 1 とした長さ）。半分ほど重ねて
    /// 並べる。離しすぎると、本来の位置から遠い場所に置いたように見える。
    private static let spacing: CGFloat = iconSize * 0.6 / radius

    var body: some View {
        let points = shownPoints
        return VStack(spacing: 2) {
            ZStack {
                rings
                listener
                ForEach(Array(apps.enumerated()), id: \.element.id) { index, display in
                    icon(display, at: points[index])
                }
            }
            .frame(width: Self.side, height: Self.side)

            caption
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
        .padding(.bottom, 10)
    }

    /// 各アプリを描く位置。重なったものは見分けて掴めるようにずらす。
    private var shownPoints: [CGPoint] {
        let points = apps.map { Stage.point(volume: $0.volume, azimuth: $0.azimuth) }
        let heldIndex = held.flatMap { held in apps.firstIndex { $0.id == held.id } }
        return Stage.spread(points, spacing: Self.spacing, fixed: heldIndex)
    }

    // MARK: - 図

    /// 外周（0%）と、50% の輪。
    private var rings: some View {
        let half = Stage.radius(forVolume: 0.5) * Self.radius
        return ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.14), lineWidth: 1)
                .frame(width: Self.radius * 2, height: Self.radius * 2)
            Circle()
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                .frame(width: half * 2, height: half * 2)
        }
    }

    /// 頭の印。上に出ている三角が鼻で、そちらが正面。
    private var listener: some View {
        ZStack {
            Nose()
                .fill(Color.secondary)
                .frame(width: 9, height: 6)
                .offset(y: -11)
            Circle()
                .fill(Color.secondary)
                .frame(width: 18, height: 18)
        }
        .accessibilityHidden(true)
    }

    // MARK: - アイコン

    private func icon(_ display: MixerModel.DisplayApp, at point: CGPoint) -> some View {
        let app = display.app
        let isHeld = held?.id == display.id
        return ZStack {
            // 鳴っている量を示す輪。計測できている（タップが張れている）
            // アプリにだけ出す。
            Circle()
                .stroke(Color.accentColor, lineWidth: 2)
                .frame(width: Self.iconSize + 10, height: Self.iconSize + 10)
                .opacity(showsLevel(display) ? Double(min(1, max(0, display.level))) : 0)
                .animation(.linear(duration: 0.05), value: display.level)

            image(display)
                .frame(width: Self.iconSize, height: Self.iconSize)
                .shadow(color: Color.black.opacity(isHeld ? 0.35 : 0.18),
                        radius: isHeld ? 8 : 3, y: isHeld ? 4 : 1)
        }
        .scaleEffect(isHeld ? 1.12 : 1)
        .opacity(iconOpacity(display))
        .contentShape(Rectangle())
        .help(helpText(display))
        .accessibilityLabel(Text(verbatim: "\(app.name) \(valueLabel(display))"))
        .onHover { inside in
            if inside {
                hoveredID = display.id
            } else if hoveredID == display.id {
                hoveredID = nil
            }
        }
        // 正面・100%（何も加工しない位置）へ戻す。一覧の数字のダブルクリックと同じ。
        .onTapGesture(count: 2) {
            lastTouchedID = display.id
            model.setPlacement(volume: 1, azimuth: 0, for: app)
        }
        // 押した位置へ飛ばさず、動かしたぶんだけ動かす。移動量は画面全体の
        // 座標で受け取る。アイコン自身の座標で受け取ると、アイコンが動くたびに
        // 基準も動いて震える。少し動かすまでは掴んだことにしない。ダブル
        // クリックの手ぶれで配置が変わらないようにするため。
        .simultaneousGesture(
            DragGesture(minimumDistance: 3, coordinateSpace: .global)
                .onChanged { value in
                    // ずらして描いているアイコンは、見えていた位置から動かし始める。
                    let start = (held?.id == display.id ? held?.start : nil) ?? point
                    if held?.id != display.id { held = Held(id: display.id, start: start) }
                    lastTouchedID = display.id
                    let moved = Stage.moved(from: start, translation: value.translation,
                                            radius: Self.radius)
                    let placement = Stage.placement(at: moved)
                    if placement.volume != display.volume || placement.azimuth != display.azimuth {
                        model.setPlacement(volume: placement.volume,
                                           azimuth: placement.azimuth, for: app)
                    }
                }
                .onEnded { _ in held = nil }
        )
        .position(x: Self.side / 2 + point.x * Self.radius,
                  y: Self.side / 2 + point.y * Self.radius)
        .zIndex(isHeld ? 2 : (hoveredID == display.id ? 1 : 0))
        // 重なりがほどけるときは滑らせる。掴んでいる間は手に遅れないよう止める。
        .animation(isHeld ? nil : .easeOut(duration: 0.18), value: point)
        .animation(.easeOut(duration: 0.12), value: isHeld)
    }

    private func image(_ display: MixerModel.DisplayApp) -> some View {
        Group {
            if let icon = display.icon {
                Image(nsImage: icon)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } else {
                Image(systemName: "app.dashed")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .foregroundStyle(Color.secondary)
            }
        }
    }

    /// 計測できていないアプリは輪が伸びようがないので、出さない。
    private func showsLevel(_ display: MixerModel.DisplayApp) -> Bool {
        display.app.isRunningOutput && display.metered
    }

    /// 鳴っていないアプリとミュート中のアプリは薄くする。
    private func iconOpacity(_ display: MixerModel.DisplayApp) -> Double {
        if display.muted { return 0.4 }
        return display.app.isRunningOutput ? 1.0 : 0.55
    }

    private func helpText(_ display: MixerModel.DisplayApp) -> String {
        // 書式つきの文言なので、原文の 100% は %% と書く。
        String(
            format: localized("%@。ドラッグで配置し、ダブルクリックで正面・100%% に戻します"),
            display.app.name
        )
    }

    // MARK: - 値の表示

    /// 触っているアプリの名前と、音量・方向。誰も触っていなければ使い方を出す。
    private var caption: some View {
        let activeID = held?.id ?? hoveredID ?? lastTouchedID
        let active = activeID.flatMap { id in apps.first { $0.id == id } }
        return Group {
            if let active {
                HStack(spacing: 8) {
                    Text(active.app.name)
                        .fontWeight(.medium)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Text(valueLabel(active))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("アイコンをドラッグして配置")
                    .foregroundStyle(.secondary)
            }
        }
        .font(.caption)
        .frame(height: 16)
        .padding(.horizontal, 14)
    }

    /// 「83%　右 40°」。ミュート中は音量の代わりにそう書く。
    private func valueLabel(_ display: MixerModel.DisplayApp) -> String {
        let volume = display.muted
            ? localized("ミュート")
            : "\(Int((display.volume * 100).rounded()))%"
        return "\(volume)　\(Stage.directionLabel(display.azimuth))"
    }
}

/// 頭の印の鼻。上向きの三角。
private struct Nose: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
