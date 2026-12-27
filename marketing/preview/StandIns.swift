import AppKit
import SwiftUI

// 撮影のときだけ、アプリの 3 つの部品を差し替える。画面の見た目には関わらないものに限る。
//
// - PanelVisibility.swift: 開いたと分かると、この Mac で鳴っているアプリを読み、メーターのために
//   音を横取りする。見本のデータだけを出したいので、何も知らせない。
// - WindowHeightSync.swift: ポップオーバーの窓の高さを変える。撮影では背景ごと 1 つの窓に置く。
// - onHover: 実際のポインタではなく、台本のポインタが乗っているかで答える（render.sh が呼び出しを scriptedHover に置き換える）。

enum PanelVisibility {
    struct Tracker: Equatable {
        enum Transition: Equatable { case opened, closed }
        let isShowing = false
        let isPendingClose = false
        mutating func update(visible: Bool, now: Date) -> Transition? { nil }
    }
}

struct PanelVisibilityReader: View {
    let onChange: (Bool) -> Void
    let onProbe: (@escaping () -> Bool) -> Void
    var body: some View { Color.clear }
}

struct WindowHeightSync: View {
    let contentHeight: CGFloat
    var body: some View { Color.clear }
}

extension View {
    func scriptedHover(perform action: @escaping (Bool) -> Void) -> some View {
        modifier(ScriptedHover(action: action))
    }
}

/// 台本のポインタの位置と、画面に出ている行の枠。
@MainActor
final class ScriptedPointer: ObservableObject {
    static let shared = ScriptedPointer()
    @Published var position = CGPoint(x: -100, y: -100)
    /// アプリの行の枠（窓の左上が原点）。台本が部品の位置を求めるのに使う。
    private(set) var rows: [UUID: CGRect] = [:]

    func setRow(_ id: UUID, _ frame: CGRect?) { rows[id] = frame }
    var sortedRows: [CGRect] { rows.values.sorted { $0.minY < $1.minY } }
}

private struct ScriptedHover: ViewModifier {
    let action: (Bool) -> Void
    @ObservedObject private var pointer = ScriptedPointer.shared
    @State private var id = UUID()
    @State private var frame = CGRect.zero

    func body(content: Content) -> some View {
        content
            .background(GeometryReader { geo in
                Color.clear.onChange(of: geo.frame(in: .global), initial: true) { _, value in
                    frame = value
                    pointer.setRow(id, value)
                }
            })
            .onChange(of: frame.contains(pointer.position)) { _, inside in action(inside) }
            .onDisappear { pointer.setRow(id, nil) }
    }
}
