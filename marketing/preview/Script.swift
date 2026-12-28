import AppKit
import SwiftUI

// 台本。その時刻の、アプリの状態とポインタを返す。時刻だけから決める（乱数や前のコマに頼らない）。
//
// 状態は、アプリが実際にその状況で出すものだけにする（marketing/screenshots/shots.js の先頭の決まりと同じ）。

/// a から b の間で 0 → 1（ゆっくり動き出して、ゆっくり止まる）。
func ramp(_ t: Double, _ a: Double, _ b: Double) -> Double {
    let p = min(1, max(0, (t - a) / (b - a)))
    return p * p * (3 - 2 * p)
}

struct Sample {
    enum App: CaseIterable { case facetime, chrome, music, system }

    static let speaker = AudioDevice(id: 1, uid: "speaker", name: sample("MacBook Air のスピーカー", "MacBook Air Speakers"))
    static let airpods = AudioDevice(id: 2, uid: "airpods", name: "AirPods Pro")

    static func sample(_ ja: String, _ en: String) -> String {
        Bundle.main.preferredLocalizations.first == "ja" ? ja : en
    }

    static let apps: [App: AudioApp] = [
        .facetime: app("com.apple.FaceTime", "FaceTime", input: true),
        .chrome: app("com.google.Chrome", "Google Chrome"),
        .music: app("com.apple.Music", sample("ミュージック", "Music")),
        .system: AudioApp(id: AudioApp.systemID, bundleID: nil, name: localized("システム音"), processObjectIDs: [],
                          isRunningOutput: true, isRunningInput: false, iconAppPID: nil),
    ]
    static let icons: [App: NSImage] = apps.compactMapValues(\.icon)

    private static func app(_ id: String, _ name: String, input: Bool = false) -> AudioApp {
        AudioApp(id: id, bundleID: id, name: name, processObjectIDs: [],
                 isRunningOutput: true, isRunningInput: input, iconAppPID: nil)
    }
}

/// 見せる順: アプリごとの音量 → 通話中の自動調整 → ミュート → 左右のバランス → デバイスごとの記憶 → 出力先。
/// 行は 3 つまでにする（4 つになると、通話の帯と合わせて右下の図に重なる）。
@MainActor
enum Script {
    static let duration = 21.5
    /// 場面を切り替える時刻。そのあと 0.3 秒かけて前のコマに重ねる。
    /// 出力先のメニューは別の窓に開くので写らない。押したところから、選んだあとへ切り替える。
    nonisolated static let dissolves = [18.5]

    private static let volumeDrag = (1.9, 3.3)
    // App Store の表紙は 5 秒目のコマなので、通話の場面が 5 秒目に出揃うようにする。
    private static let call = 4.6..<7.6
    private static let alertStart = 8.2
    private static let muteClick = 9.5
    private static let balanceDrag = (11.1, 12.3)
    private static let onAirPods = 14.3..<16.8
    private static let outputClick = 18.4

    static let presses = [1.8...3.5, 11.0...12.5]
    static let clicks = [muteClick, outputClick]
    static let touches = [0.9...4.2, 8.5...13.6, 17.4...19.9]

    static func apply(_ t: Double, to model: MixerModel) {
        let calling = call.contains(t)
        let airpods = onAirPods.contains(t)
        let duck = 1 - 0.8 * (ramp(t, call.lowerBound, call.lowerBound + 0.35) - ramp(t, call.upperBound, call.upperBound + 0.35))

        func wave(_ seed: Double) -> Double {
            0.8 + 0.2 * sin(t * 7.3 + seed) * sin(t * 2.9 + seed * 1.7)
        }
        func row(_ key: Sample.App, volume: Double, peak: Double, seed: Double, muted: Bool = false,
                 balance: Double = 0, output: String? = nil) -> MixerModel.DisplayApp {
            let ducks = key == .chrome || key == .music
            return .init(app: Sample.apps[key]!, icon: Sample.icons[key], volume: Float(volume), muted: muted,
                         balance: Float(balance), level: muted ? 0 : Float(peak * volume * wave(seed) * (ducks ? duck : 1)),
                         metered: true, trouble: nil, outputDeviceUID: output, ducked: calling && ducks)
        }

        var rows: [MixerModel.DisplayApp] = []
        if calling { rows.append(row(.facetime, volume: 1, peak: 0.55, seed: 0.4)) }
        if airpods {
            rows.append(row(.chrome, volume: 0.6, peak: 0.66, seed: 1.1))
            rows.append(row(.music, volume: 0.4, peak: 0.62, seed: 2.3))
            rows.append(row(.system, volume: 0.5, peak: 0, seed: 0))
        } else {
            rows.append(row(.chrome, volume: chromeVolume(t), peak: 0.66, seed: 1.1))
            rows.append(row(.music, volume: 1, peak: 0.62, seed: 2.3, balance: musicBalance(t),
                            output: t >= dissolves[0] ? Sample.airpods.uid : nil))
            if t >= alertStart { rows.append(row(.system, volume: 1, peak: 0.75, seed: 3.6, muted: t >= muteClick)) }
        }

        let device = airpods ? Sample.airpods : Sample.speaker
        model.permission = .authorized
        model.outputDevices = [Sample.airpods, Sample.speaker]
        model.currentOutputUID = device.uid
        model.outputName = device.name
        model.masterVolume = airpods ? 0.45 : 0.62
        model.masterMuted = false
        model.duckingReason = calling ? "FaceTime" : nil
        model.apps = rows
    }

    private static func chromeVolume(_ t: Double) -> Double { 1 - 0.7 * ramp(t, volumeDrag.0, volumeDrag.1) }
    private static func musicBalance(_ t: Double) -> Double { -0.6 * ramp(t, balanceDrag.0, balanceDrag.1) }

    // MARK: - ポインタ

    /// 行の中の部品の位置（行の左上から）。アプリの画面（AppRowView）の寸法に合わせる。
    enum Part {
        case volume(Double), balance(Double), mute, output

        func point(in row: CGRect) -> CGPoint {
            let track = (min: 78.0, max: 406.0)
            switch self {
            case .volume(let v): return .init(x: row.minX + track.min + 9 + v * (track.max - track.min - 18), y: row.minY + 36.5)
            case .balance(let b): return .init(x: row.minX + track.min + (b + 1) / 2 * (track.max - track.min), y: row.minY + 51)
            case .mute: return .init(x: row.minX + 62, y: row.minY + 44)
            case .output: return .init(x: row.minX + 325, y: row.minY + 19)
            }
        }
    }

    private static let rest = CGPoint(x: 420, y: 330)

    static func pointer(_ t: Double, rows: [CGRect]) -> CGPoint {
        func at(_ index: Int, _ part: Part) -> CGPoint { rows.indices.contains(index) ? part.point(in: rows[index]) : rest }
        func move(_ a: Double, _ b: Double, _ from: CGPoint, _ to: CGPoint) -> CGPoint {
            let p = ramp(t, a, b)
            return .init(x: from.x + (to.x - from.x) * p, y: from.y + (to.y - from.y) * p)
        }
        switch t {
        case ..<1.8: return move(0.9, 1.7, rest, at(0, .volume(1)))
        case ..<3.5: return at(0, .volume(chromeVolume(t)))
        case ..<8.0: return move(3.5, 4.2, at(0, .volume(0.3)), rest)
        case ..<10.0: return move(8.5, 9.2, rest, at(2, .mute))
        case ..<11.0: return move(10.2, 10.9, at(2, .mute), at(1, .balance(0)))
        case ..<12.8: return at(1, .balance(musicBalance(t)))
        case ..<17.0: return move(12.9, 13.6, at(1, .balance(-0.6)), rest)
        case ..<19.0: return move(17.4, 18.1, rest, at(1, .output))
        default: return move(19.2, 19.9, at(1, .output), rest)
        }
    }
}
