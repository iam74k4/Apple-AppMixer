import Foundation

// アプリの音を、頭のまわりの決まった方向から聞こえるようにする処理（配置）。
//
// 方向は方位角で持つ。単位はラジアンで、0 が正面、+ が右、±π が真うしろ。
//
// やっているのは「両耳の差」を付けることだけ:
//   - 遠い側の耳へは、音が頭を回り込むぶんだけ遅れて届く（最大 0.66ms ほど）
//   - 遠い側の耳では、頭の陰になって高い音が削れる
//   - うしろの音は、耳たぶの陰になって両耳とも高い音が少し削れる
//   - 横へ寄るほどステレオの幅を畳み、真横より先は 1 点（モノラル）にする
//
// 近い側の耳には原音をそのまま渡す。持ち上げる処理は一つも無いので、
// どこに置いても 100% を超えて歪むことはない。正面（0）では上の四つが
// すべて「何もしない」になり、入力がそのまま出る。
//
// 実測の頭部伝達関数（HRTF）ではなく、球を頭に見立てた近似。左右ははっきり
// 分かれ、前後は音色の違いとして出る。CoreAudio にも Accelerate にも触らない
// ので、手作りのバッファでそのままテストできる。

/// 方位角の計算。
enum Azimuth {

    /// 角度を (-π, π] に収める。数でない値は正面として扱う。
    static func wrapped(_ azimuth: Float) -> Float {
        guard azimuth.isFinite else { return 0 }
        var a = azimuth.truncatingRemainder(dividingBy: 2 * .pi)
        if a > .pi { a -= 2 * .pi }
        if a <= -.pi { a += 2 * .pi }
        return a
    }

    /// `current` から `target` へ、近い回りで最大 `maxStep` だけ進めた角度。
    static func stepped(from current: Float, toward target: Float, maxStep: Float) -> Float {
        let difference = wrapped(target - current)
        if abs(difference) <= maxStep { return target }
        return wrapped(current + (difference > 0 ? maxStep : -maxStep))
    }
}

/// 両耳の差の付け方。
enum Binaural {

    /// 頭の半径（m）と音速（m/s）。両耳に届く時間差の計算に使う。
    static let headRadius: Float = 0.0875
    static let speedOfSound: Float = 343

    /// 方向を動かす速さの上限（ラジアン/秒）。遅れの長さを急に変えると音程が
    /// 揺れて聞こえるため、置き直しても半周に 0.5 秒ほどかけて回り込ませる。
    static let maxSlew: Float = 6

    /// 頭の陰で削れ始める高さ（Hz）と、真横で削る量（0...1）。
    static let shadowCorner: Float = 1300
    static let maxShadowCut: Float = 0.85
    /// 遠い側の耳の全体の下げ幅。低い音は頭を回り込むので、わずかに留める。
    static let maxBodyCut: Float = 0.25
    /// うしろの音で削れ始める高さ（Hz）と、真うしろで削る量（0...1）。
    static let rearCorner: Float = 2500
    static let maxRearCut: Float = 0.55

    /// 遅れの上限（サンプル）。遅延線の長さに収めるための歯止め。
    static let maxDelaySamples: Float = 1000

    /// ある方向に対して、音に掛ける処理の量。
    struct Parameters: Equatable {
        /// ステレオの幅を畳む量（0 でそのまま、1 でモノラル）。
        var collapse: Float
        /// 左右それぞれの耳への遅れ（サンプル）。近い側は 0。
        var delayLeft: Float
        var delayRight: Float
        /// 左右それぞれの耳で、頭の陰として高い音を削る量（0 で削らない）。
        var shadowLeft: Float
        var shadowRight: Float
        /// 左右それぞれの耳の全体の倍率（1 でそのまま）。
        var bodyLeft: Float
        var bodyRight: Float
        /// うしろの音として、両耳の高い音を削る量（0 で削らない）。
        var rear: Float

        /// 正面。何もしない。
        static let front = Parameters(
            collapse: 0, delayLeft: 0, delayRight: 0,
            shadowLeft: 0, shadowRight: 0, bodyLeft: 1, bodyRight: 1, rear: 0
        )

        init(collapse: Float, delayLeft: Float, delayRight: Float,
             shadowLeft: Float, shadowRight: Float,
             bodyLeft: Float, bodyRight: Float, rear: Float) {
            self.collapse = collapse
            self.delayLeft = delayLeft
            self.delayRight = delayRight
            self.shadowLeft = shadowLeft
            self.shadowRight = shadowRight
            self.bodyLeft = bodyLeft
            self.bodyRight = bodyRight
            self.rear = rear
        }

        init(azimuth: Float, sampleRate: Float) {
            let a = Azimuth.wrapped(azimuth)
            let lateral = sinf(a)                 // + が右
            let amount = min(1, abs(lateral))     // どれだけ横か（0...1）
            let forward = cosf(a)                 // + が前
            let frontness = max(0, forward)
            let rearness = max(0, -forward)

            // 前半分では横へ寄るほど畳み、真横より先は 1 点にする。
            collapse = 1 - frontness * frontness

            // 球の頭を回り込む道のりの差（Woodworth の式）。
            let seconds = (Binaural.headRadius / Binaural.speedOfSound) * (asinf(amount) + amount)
            let delay = min(seconds * sampleRate, Binaural.maxDelaySamples)
            let shadow = Binaural.maxShadowCut * powf(amount, 0.75)
            let body = 1 - Binaural.maxBodyCut * amount

            if lateral >= 0 {
                // 右にある。遠いのは左耳。
                delayLeft = delay; delayRight = 0
                shadowLeft = shadow; shadowRight = 0
                bodyLeft = body; bodyRight = 1
            } else {
                delayLeft = 0; delayRight = delay
                shadowLeft = 0; shadowRight = shadow
                bodyLeft = 1; bodyRight = body
            }
            rear = Binaural.maxRearCut * rearness
        }
    }
}

/// 1 アプリぶんの配置の処理。IOProc（オーディオスレッド）から呼ぶ。
///
/// `targetAzimuth` だけを UI が書き、それ以外は IOProc だけが触る。TapState と
/// 同じ理由で同期は取らない（整列した 4 バイトの Float で、書き手は一つ）。
/// 確保は init の 1 回だけで、process は確保もロックもしない。
final class BinauralKernel: @unchecked Sendable {

    /// UI が書く、置きたい方向（ラジアン、(-π, π]）。
    var targetAzimuth: Float = 0
    /// いま鳴らしている方向。目標へ向かって回り込む。
    private(set) var currentAzimuth: Float = 0

    /// 配置の処理が要るか。正面に置かれ、回り込みも終わっていれば要らない。
    /// 呼び出し側は、要らない間はこの処理を通さず入力をそのまま扱う。
    var isEngaged: Bool { targetAzimuth != 0 || currentAzimuth != 0 }

    private var parameters = Binaural.Parameters.front
    private var sampleRate: Float = 48_000
    private var shadowRate: Float = 0
    private var rearRate: Float = 0

    /// 遅延線。2 のべき乗の長さにして、添字は mask で折り返す。
    private static let capacity = 1024
    private static let mask = capacity - 1
    private let lineLeft: UnsafeMutablePointer<Float>
    private let lineRight: UnsafeMutablePointer<Float>
    private var writeIndex = 0

    /// 高い音を削るフィルタの状態（低い成分の追従値）。
    private var shadowStateLeft: Float = 0
    private var shadowStateRight: Float = 0
    private var rearStateLeft: Float = 0
    private var rearStateRight: Float = 0

    /// 次に process が呼ばれたら、遅延線とフィルタを空にしてから始める。
    private var needsReset = true

    init() {
        lineLeft = .allocate(capacity: Self.capacity)
        lineRight = .allocate(capacity: Self.capacity)
        lineLeft.initialize(repeating: 0, count: Self.capacity)
        lineRight.initialize(repeating: 0, count: Self.capacity)
        prepare(sampleRate: 48_000)
    }

    deinit {
        lineLeft.deinitialize(count: Self.capacity)
        lineLeft.deallocate()
        lineRight.deinitialize(count: Self.capacity)
        lineRight.deallocate()
    }

    /// サンプルレートを決める。IOProc を動かす前に呼ぶこと。
    func prepare(sampleRate rate: Float) {
        sampleRate = rate > 0 ? rate : 48_000
        shadowRate = 1 - expf(-2 * .pi * Binaural.shadowCorner / sampleRate)
        rearRate = 1 - expf(-2 * .pi * Binaural.rearCorner / sampleRate)
        parameters = Binaural.Parameters(azimuth: currentAzimuth, sampleRate: sampleRate)
        needsReset = true
    }

    /// いまの方向を目標に揃える（回り込ませずにその方向から始める）。
    /// 新しく張るタップで、鳴り始めに音が正面から滑ってくるのを防ぐ。
    func snapToTarget() {
        currentAzimuth = targetAzimuth
        parameters = Binaural.Parameters(azimuth: currentAzimuth, sampleRate: sampleRate)
    }

    /// この処理を通さなかった周期に呼ぶ。次に通すとき、前に通したときの
    /// 残り（古い音の入った遅延線）から始めないようにする。
    func markIdle() {
        needsReset = true
    }

    /// 左右 1 組の入力を、置いた方向から聞こえるようにして出力へ書く。
    ///
    /// `stride` はサンプルの間隔。インターリーブなら 2（L R L R …）、
    /// チャンネルごとに別のバッファなら 1。入力と出力は別の領域であること。
    func process(
        inLeft: UnsafePointer<Float>, inRight: UnsafePointer<Float>,
        outLeft: UnsafeMutablePointer<Float>, outRight: UnsafeMutablePointer<Float>,
        stride: Int, frames: Int
    ) {
        guard frames > 0 else { return }
        if needsReset {
            lineLeft.update(repeating: 0, count: Self.capacity)
            lineRight.update(repeating: 0, count: Self.capacity)
            shadowStateLeft = 0; shadowStateRight = 0
            rearStateLeft = 0; rearStateRight = 0
            writeIndex = 0
            needsReset = false
        }

        // 方向を目標へ寄せ、この周期の始めと終わりの処理量を決める。
        // 周期の中は直線でつなぐので、どの量も途切れずに変わる。
        let start = parameters
        var end = start
        let target = targetAzimuth
        if currentAzimuth != target {
            let maxStep = Binaural.maxSlew * Float(frames) / sampleRate
            currentAzimuth = Azimuth.stepped(from: currentAzimuth, toward: target, maxStep: maxStep)
            end = Binaural.Parameters(azimuth: currentAzimuth, sampleRate: sampleRate)
            parameters = end
        }

        let scale = 1 / Float(frames)
        var collapse = start.collapse
        var delayLeft = start.delayLeft, delayRight = start.delayRight
        var shadowLeft = start.shadowLeft, shadowRight = start.shadowRight
        var bodyLeft = start.bodyLeft, bodyRight = start.bodyRight
        var rear = start.rear
        let collapseStep = (end.collapse - start.collapse) * scale
        let delayLeftStep = (end.delayLeft - start.delayLeft) * scale
        let delayRightStep = (end.delayRight - start.delayRight) * scale
        let shadowLeftStep = (end.shadowLeft - start.shadowLeft) * scale
        let shadowRightStep = (end.shadowRight - start.shadowRight) * scale
        let bodyLeftStep = (end.bodyLeft - start.bodyLeft) * scale
        let bodyRightStep = (end.bodyRight - start.bodyRight) * scale
        let rearStep = (end.rear - start.rear) * scale

        // ループの中でクラスの項目に触れないよう、手元へ写しておく。
        let left = lineLeft, right = lineRight
        let mask = Self.mask
        let shadowRate = self.shadowRate, rearRate = self.rearRate
        var index = writeIndex
        var shadowL = shadowStateLeft, shadowR = shadowStateRight
        var rearL = rearStateLeft, rearR = rearStateRight

        for n in 0..<frames {
            collapse += collapseStep
            delayLeft += delayLeftStep; delayRight += delayRightStep
            shadowLeft += shadowLeftStep; shadowRight += shadowRightStep
            bodyLeft += bodyLeftStep; bodyRight += bodyRightStep
            rear += rearStep

            // 幅を畳む。畳む量が 0 なら左右はそのまま、1 なら同じ音になる。
            let l = inLeft[n * stride], r = inRight[n * stride]
            let side = (l - r) * 0.5 * collapse
            left[index] = l - side
            right[index] = r + side

            // 遅らせて読む。小数ぶんは隣との間を直線で補う。遅れが 0 なら
            // いま書いたサンプルがそのまま出る。
            let wholeLeft = Int(delayLeft), wholeRight = Int(delayRight)
            let partLeft = delayLeft - Float(wholeLeft), partRight = delayRight - Float(wholeRight)
            let nearLeft = left[(index - wholeLeft) & mask]
            let nearRight = right[(index - wholeRight) & mask]
            var xl = nearLeft + partLeft * (left[(index - wholeLeft - 1) & mask] - nearLeft)
            var xr = nearRight + partRight * (right[(index - wholeRight - 1) & mask] - nearRight)
            index = (index + 1) & mask

            // 頭の陰。低い成分の追従値との差（＝高い成分）を、量のぶんだけ引く。
            shadowL += shadowRate * (xl - shadowL)
            shadowR += shadowRate * (xr - shadowR)
            xl -= shadowLeft * (xl - shadowL)
            xr -= shadowRight * (xr - shadowR)

            // うしろ。両耳に同じ量。
            rearL += rearRate * (xl - rearL)
            rearR += rearRate * (xr - rearR)
            xl -= rear * (xl - rearL)
            xr -= rear * (xr - rearR)

            outLeft[n * stride] = xl * bodyLeft
            outRight[n * stride] = xr * bodyRight
        }

        writeIndex = index
        // 無音が続くと状態が限りなく 0 に近い値（非正規化数）へ沈み、演算が
        // 極端に遅くなる CPU がある。聞こえない大きさになったら 0 に落とす。
        shadowStateLeft = abs(shadowL) < 1e-15 ? 0 : shadowL
        shadowStateRight = abs(shadowR) < 1e-15 ? 0 : shadowR
        rearStateLeft = abs(rearL) < 1e-15 ? 0 : rearL
        rearStateRight = abs(rearR) < 1e-15 ? 0 : rearR
    }
}
