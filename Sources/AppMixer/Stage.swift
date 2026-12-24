import Foundation

/// 配置画面（ステージ）の座標と、音量・方向との対応。
///
/// 座標は頭を原点、外周を 1 とする。x は右が正、y は下が正（画面と同じ向き）で、
/// 上が正面。頭からの距離が音量、頭から見た向きが方向を表す。近いほど大きく、
/// 外周で 0% になる。
///
/// 一覧のスライダーと同じ音量を別の見せ方で動かすだけなので、ここで決めた
/// 位置を別に保存はしない。位置は音量と方向からいつでも求め直せる。
enum Stage {

    /// 100% の距離。これより内側に置いても 100% のまま。
    /// 0 にすると頭の印とアイコンが重なるうえ、向きが決められなくなる。
    static let nearRadius: CGFloat = 0.24

    /// 正面付近はここに吸着させる（ラジアン。およそ 4°）。正面は「何も
    /// 加工しない」位置なので、目で見て正面なのに数度ずれたまま残さない。
    static let frontDetent: Float = 0.07

    /// 音量の両端も吸着させる。外周に置いたのに 1% 残る、を防ぐ。
    static let volumeDetent: Float = 0.015

    /// 音量と方向。
    struct Placement: Equatable {
        var volume: Float
        var azimuth: Float
    }

    /// 音量（0...1）に対応する、頭からの距離。
    static func radius(forVolume volume: Float) -> CGFloat {
        let v = CGFloat(max(0, min(1, volume)))
        return nearRadius + (1 - v) * (1 - nearRadius)
    }

    /// 頭からの距離に対応する音量（0...1）。
    static func volume(atRadius radius: CGFloat) -> Float {
        let r = max(nearRadius, min(1, radius))
        let v = Float(1 - (r - nearRadius) / (1 - nearRadius))
        if v > 1 - volumeDetent { return 1 }
        if v < volumeDetent { return 0 }
        return v
    }

    /// 音量と方向から、ステージ上の位置を求める。
    static func point(volume: Float, azimuth: Float) -> CGPoint {
        let r = radius(forVolume: volume)
        let a = CGFloat(Azimuth.wrapped(azimuth))
        return CGPoint(x: r * sin(a), y: -r * cos(a))
    }

    /// ステージ上の位置から、音量と方向を求める。外周の外は外周へ、
    /// 100% の輪の内側は 100% へ収める。
    static func placement(at point: CGPoint) -> Placement {
        let r = hypot(point.x, point.y)
        // 頭の真上では向きが決まらない。正面として扱う。
        var azimuth: Float = r < 0.02 ? 0 : Float(atan2(point.x, -point.y))
        if abs(azimuth) < frontDetent { azimuth = 0 }
        return Placement(volume: volume(atRadius: r), azimuth: Azimuth.wrapped(azimuth))
    }

    /// ドラッグの開始時の位置と移動量（pt）から、新しい位置を求める。
    ///
    /// 押した位置へ飛ばさず、動かしたぶんだけ動かす（Balance.dragged と同じ理由）。
    /// `radius` は外周の半径（pt）。
    static func moved(from start: CGPoint, translation: CGSize, radius: CGFloat) -> CGPoint {
        guard radius > 0 else { return start }
        return CGPoint(x: start.x + translation.width / radius,
                       y: start.y + translation.height / radius)
    }

    /// 表示用の文言。「正面」「右 40°」「左うしろ 130°」「真うしろ」。
    static func directionLabel(_ azimuth: Float) -> String {
        let degrees = Int((Azimuth.wrapped(azimuth) * 180 / .pi).rounded())
        let size = abs(degrees)
        if size <= 4 { return localized("正面") }
        if size >= 176 { return localized("真うしろ") }
        let side: String
        if size <= 90 {
            side = degrees < 0 ? localized("左") : localized("右")
        } else {
            side = degrees < 0 ? localized("左うしろ") : localized("右うしろ")
        }
        return "\(side) \(size)°"
    }

    /// 重なったアイコンを、見分けて掴めるように横へ少しずつずらした位置を返す。
    ///
    /// 何も動かしていないアプリはすべて「正面・100%」の同じ点に来る。そのまま
    /// 描くといちばん上の 1 つしか見えない。`spacing` より近いもの同士を
    /// ひとまとまりにし、まとまりの中心から、頭を囲む輪に沿う向きへ等間隔に
    /// 並べる。表示だけのずらしで、音量と方向は変えない。
    ///
    /// - Parameters:
    ///   - points: 本来の位置。並びの順がそのままずらす順になる。
    ///   - spacing: 隣とあける間隔。
    ///   - fixed: ずらさない要素の添字（掴んでいるアイコン）。手の下から
    ///     逃げないよう、まとまりにも入れない。
    static func spread(_ points: [CGPoint], spacing: CGFloat, fixed: Int? = nil) -> [CGPoint] {
        guard points.count > 1, spacing > 0 else { return points }

        // 近いもの同士をつないで、まとまりの代表（いちばん若い添字）を求める。
        var parent = Array(points.indices)
        func root(of index: Int) -> Int {
            var i = index
            while parent[i] != i { i = parent[i] }
            return i
        }
        for i in points.indices where i != fixed {
            for j in points.indices where j > i && j != fixed {
                let distance = hypot(points[i].x - points[j].x, points[i].y - points[j].y)
                guard distance < spacing else { continue }
                let a = root(of: i), b = root(of: j)
                if a != b { parent[max(a, b)] = min(a, b) }
            }
        }

        var groups: [Int: [Int]] = [:]
        for i in points.indices where i != fixed {
            groups[root(of: i), default: []].append(i)
        }

        var result = points
        for members in groups.values where members.count > 1 {
            let count = CGFloat(members.count)
            let center = CGPoint(
                x: members.reduce(0) { $0 + points[$1].x } / count,
                y: members.reduce(0) { $0 + points[$1].y } / count
            )
            // 頭から見て横切る向き。右へ並ぶ向きを正にする。
            let length = hypot(center.x, center.y)
            var tangent = length < 1e-6
                ? CGPoint(x: 1, y: 0)
                : CGPoint(x: -center.y / length, y: center.x / length)
            if tangent.x < -1e-6 { tangent = CGPoint(x: -tangent.x, y: -tangent.y) }

            for (order, index) in members.enumerated() {
                let offset = (CGFloat(order) - (count - 1) / 2) * spacing
                result[index] = CGPoint(x: center.x + tangent.x * offset,
                                        y: center.y + tangent.y * offset)
            }
        }
        return result
    }
}
