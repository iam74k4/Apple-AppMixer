import XCTest
@testable import AppMixer

/// 置いた方向から聞こえるようにする処理。HAL には触らない。
final class BinauralTests: XCTestCase {

    private let rate: Float = 48_000
    private let right: Float = .pi / 2
    private let left: Float = -.pi / 2

    // MARK: - 角度

    func testWrappedKeepsAnglesInRange() {
        XCTAssertEqual(Azimuth.wrapped(0), 0)
        XCTAssertEqual(Azimuth.wrapped(1), 1)
        XCTAssertEqual(Azimuth.wrapped(.pi), .pi)
        // -π は +π と同じ向き。片方に寄せる。
        XCTAssertEqual(Azimuth.wrapped(-.pi), .pi)
        XCTAssertEqual(Azimuth.wrapped(3 * .pi / 2), -.pi / 2, accuracy: 1e-5)
        XCTAssertEqual(Azimuth.wrapped(-3 * .pi / 2), .pi / 2, accuracy: 1e-5)
        XCTAssertEqual(Azimuth.wrapped(4 * .pi + 0.25), 0.25, accuracy: 1e-5)
    }

    func testWrappedTreatsNonNumbersAsFront() {
        XCTAssertEqual(Azimuth.wrapped(.nan), 0)
        XCTAssertEqual(Azimuth.wrapped(.infinity), 0)
    }

    func testSteppedMovesAtMostOneStep() {
        XCTAssertEqual(Azimuth.stepped(from: 0, toward: 1, maxStep: 0.25), 0.25, accuracy: 1e-6)
        XCTAssertEqual(Azimuth.stepped(from: 0, toward: -1, maxStep: 0.25), -0.25, accuracy: 1e-6)
        // 届く距離なら目標そのものを返す（誤差を残さない）。
        XCTAssertEqual(Azimuth.stepped(from: 0.9, toward: 1, maxStep: 0.25), 1)
    }

    func testSteppedTakesShortWayAroundTheBack() {
        // 右うしろ（170°）から左うしろ（-170°）へは、うしろを通れば 20°。
        let from: Float = 170 * .pi / 180
        let to: Float = -170 * .pi / 180
        let next = Azimuth.stepped(from: from, toward: to, maxStep: 0.1)
        XCTAssertEqual(next, from + 0.1, accuracy: 1e-5)
        // 真うしろをまたいでも範囲に収まる。
        let across = Azimuth.stepped(from: from, toward: to, maxStep: 0.3)
        XCTAssertEqual(across, Azimuth.wrapped(from + 0.3), accuracy: 1e-5)
        XCTAssertLessThan(across, 0)
    }

    // MARK: - 処理の量

    func testFrontDoesNothing() {
        XCTAssertEqual(Binaural.Parameters(azimuth: 0, sampleRate: rate), .front)
    }

    func testRightDelaysAndShadowsLeftEar() {
        let p = Binaural.Parameters(azimuth: right, sampleRate: rate)
        // 近い耳（右）には何もしない。
        XCTAssertEqual(p.delayRight, 0)
        XCTAssertEqual(p.shadowRight, 0)
        XCTAssertEqual(p.bodyRight, 1)
        // 遠い耳（左）は遅れ、高い音が削れ、わずかに小さい。
        XCTAssertGreaterThan(p.delayLeft, 0)
        XCTAssertEqual(p.shadowLeft, Binaural.maxShadowCut, accuracy: 1e-5)
        XCTAssertEqual(p.bodyLeft, 1 - Binaural.maxBodyCut, accuracy: 1e-5)
        // 真横は 1 点。うしろの処理はまだ掛からない。
        XCTAssertEqual(p.collapse, 1, accuracy: 1e-5)
        XCTAssertEqual(p.rear, 0, accuracy: 1e-5)
    }

    func testLeftMirrorsRight() {
        let r = Binaural.Parameters(azimuth: 0.7, sampleRate: rate)
        let l = Binaural.Parameters(azimuth: -0.7, sampleRate: rate)
        XCTAssertEqual(l.delayRight, r.delayLeft, accuracy: 1e-5)
        XCTAssertEqual(l.delayLeft, r.delayRight)
        XCTAssertEqual(l.shadowRight, r.shadowLeft, accuracy: 1e-6)
        XCTAssertEqual(l.shadowLeft, r.shadowRight)
        XCTAssertEqual(l.bodyRight, r.bodyLeft, accuracy: 1e-6)
        XCTAssertEqual(l.collapse, r.collapse, accuracy: 1e-6)
        XCTAssertEqual(l.rear, r.rear, accuracy: 1e-6)
    }

    func testSideDelayMatchesHeadSize() {
        // 半径 8.75cm の頭の真横で 0.656ms。48kHz では 31.5 サンプル。
        let p = Binaural.Parameters(azimuth: right, sampleRate: rate)
        XCTAssertEqual(p.delayLeft, 31.5, accuracy: 0.3)
        // サンプルレートに比例する。
        let high = Binaural.Parameters(azimuth: right, sampleRate: 96_000)
        XCTAssertEqual(high.delayLeft, p.delayLeft * 2, accuracy: 0.01)
    }

    func testBehindDullsBothEarsWithoutLeaning() {
        let p = Binaural.Parameters(azimuth: .pi, sampleRate: rate)
        XCTAssertEqual(p.rear, Binaural.maxRearCut, accuracy: 1e-5)
        XCTAssertEqual(p.collapse, 1, accuracy: 1e-5)
        // 真うしろは左右のどちらにも寄らない。
        XCTAssertEqual(p.delayLeft, 0, accuracy: 0.01)
        XCTAssertEqual(p.delayRight, 0, accuracy: 0.01)
        XCTAssertEqual(p.bodyLeft, 1, accuracy: 1e-4)
        XCTAssertEqual(p.bodyRight, 1, accuracy: 1e-4)
    }

    func testWidthNarrowsGraduallyTowardTheSide() {
        let near = Binaural.Parameters(azimuth: 0.2, sampleRate: rate).collapse
        let mid = Binaural.Parameters(azimuth: 0.8, sampleRate: rate).collapse
        XCTAssertGreaterThan(near, 0)
        XCTAssertLessThan(near, 0.1)
        XCTAssertGreaterThan(mid, near)
        XCTAssertLessThan(mid, 1)
    }

    func testNoDirectionBoostsAnything() {
        // どこに置いても、持ち上げる量が一つも無いこと（100% を超えて歪まない）。
        for step in -180...180 {
            let p = Binaural.Parameters(azimuth: Float(step) * .pi / 180, sampleRate: rate)
            for body in [p.bodyLeft, p.bodyRight] {
                XCTAssertLessThanOrEqual(body, 1)
                XCTAssertGreaterThan(body, 0)
            }
            for cut in [p.shadowLeft, p.shadowRight, p.rear, p.collapse] {
                XCTAssertGreaterThanOrEqual(cut, 0)
                XCTAssertLessThanOrEqual(cut, 1.00001)
            }
            for delay in [p.delayLeft, p.delayRight] {
                XCTAssertGreaterThanOrEqual(delay, 0)
                XCTAssertLessThanOrEqual(delay, 32)
            }
        }
    }

    func testDelayIsCappedForAbsurdSampleRates() {
        let p = Binaural.Parameters(azimuth: right, sampleRate: 10_000_000)
        XCTAssertEqual(p.delayLeft, Binaural.maxDelaySamples)
    }

    // MARK: - 処理そのもの

    /// 左右の入力を 1 回で通した結果。
    private func run(_ kernel: BinauralKernel, left: [Float], right: [Float]) -> (left: [Float], right: [Float]) {
        var outLeft = [Float](repeating: 0, count: left.count)
        var outRight = [Float](repeating: 0, count: left.count)
        left.withUnsafeBufferPointer { l in
            right.withUnsafeBufferPointer { r in
                outLeft.withUnsafeMutableBufferPointer { ol in
                    outRight.withUnsafeMutableBufferPointer { or in
                        kernel.process(inLeft: l.baseAddress!, inRight: r.baseAddress!,
                                       outLeft: ol.baseAddress!, outRight: or.baseAddress!,
                                       stride: 1, frames: left.count)
                    }
                }
            }
        }
        return (outLeft, outRight)
    }

    private func kernel(at azimuth: Float) -> BinauralKernel {
        let k = BinauralKernel()
        k.prepare(sampleRate: rate)
        k.targetAzimuth = Azimuth.wrapped(azimuth)
        k.snapToTarget()
        return k
    }

    private func sine(_ frequency: Float, count: Int, amplitude: Float = 0.5) -> [Float] {
        (0..<count).map { amplitude * sinf(2 * .pi * frequency * Float($0) / rate) }
    }

    /// 立ち上がりを除いた実効値。
    private func rms(_ values: [Float], skipping: Int = 2_000) -> Float {
        let tail = values.dropFirst(skipping)
        return sqrtf(tail.reduce(0) { $0 + $1 * $1 } / Float(tail.count))
    }

    func testFrontPassesInputThroughBitForBit() {
        let k = kernel(at: 0)
        XCTAssertFalse(k.isEngaged)
        let l: [Float] = [0.1, -0.2, 0.3, -0.4, 0.5, 0.123456]
        let r: [Float] = [-0.6, 0.7, -0.8, 0.9, 0.0, -0.654321]
        let out = run(k, left: l, right: r)
        XCTAssertEqual(out.left, l)
        XCTAssertEqual(out.right, r)
    }

    func testRightPlacementReachesLeftEarLateAndSofter() {
        let k = kernel(at: right)
        XCTAssertTrue(k.isEngaged)
        var impulse = [Float](repeating: 0, count: 128)
        impulse[0] = 1
        let out = run(k, left: impulse, right: impulse)

        // 近い耳（右）には、その瞬間に元の大きさで届く。
        XCTAssertEqual(out.right[0], 1)
        XCTAssertEqual(out.right[1...].map(abs).max() ?? 1, 0, accuracy: 1e-6)

        // 遠い耳（左）には 31.5 サンプル遅れて届く。それまでは無音。
        XCTAssertEqual(out.left[..<31].map(abs).max() ?? 1, 0, accuracy: 1e-6)
        XCTAssertGreaterThan(abs(out.left[31]) + abs(out.left[32]), 0.05)
        // 削って小さくするだけで、持ち上げない。
        XCTAssertLessThan(out.left.map(abs).max() ?? 1, 0.6)
    }

    func testLeftPlacementMirrorsRight() {
        var impulse = [Float](repeating: 0, count: 96)
        impulse[0] = 1
        let toRight = run(kernel(at: right), left: impulse, right: impulse)
        let toLeft = run(kernel(at: left), left: impulse, right: impulse)
        for n in 0..<impulse.count {
            XCTAssertEqual(toLeft.right[n], toRight.left[n], accuracy: 1e-6)
            XCTAssertEqual(toLeft.left[n], toRight.right[n], accuracy: 1e-6)
        }
    }

    func testSideCollapsesStereoToOnePoint() {
        // 左だけに入った音も、右に置けば右耳から聞こえる。
        let k = kernel(at: right)
        let count = 4_000
        let out = run(k, left: [Float](repeating: 1, count: count),
                      right: [Float](repeating: 0, count: count))
        XCTAssertEqual(out.right[0], 0.5)
        XCTAssertEqual(out.right[count - 1], 0.5)
        // 遠い耳は、変化の無い音（低い音の極限）では全体の下げ幅だけ小さい。
        XCTAssertEqual(out.left[count - 1], 0.5 * (1 - Binaural.maxBodyCut), accuracy: 1e-3)
    }

    func testFarEarLosesHighsMoreThanLows() {
        let count = 8_000
        let high = sine(6_000, count: count)
        let low = sine(100, count: count)
        let highOut = run(kernel(at: right), left: high, right: high)
        let lowOut = run(kernel(at: right), left: low, right: low)

        // 近い耳は原音のまま。
        XCTAssertEqual(rms(highOut.right), rms(high), accuracy: 1e-4)
        // 高い音は頭の陰で大きく削れ、低い音は回り込んでほとんど残る。
        XCTAssertLessThan(rms(highOut.left) / rms(highOut.right), 0.3)
        XCTAssertGreaterThan(rms(lowOut.left) / rms(lowOut.right), 0.65)
    }

    func testBehindDullsBothEarsEqually() {
        let count = 8_000
        let high = sine(8_000, count: count)
        let low = sine(100, count: count)
        let highOut = run(kernel(at: .pi), left: high, right: high)
        let lowOut = run(kernel(at: .pi), left: low, right: low)

        XCTAssertEqual(rms(highOut.left), rms(highOut.right), accuracy: 1e-3)
        XCTAssertLessThan(rms(highOut.left) / rms(high), 0.7)
        // 低い音はうしろでも変わらない。
        XCTAssertEqual(rms(lowOut.left), rms(low), accuracy: 0.01)
    }

    func testOutputNeverExceedsInputPeak() {
        // 最悪に近い入力（左右逆相の矩形波）でも、どの方向でも元のピークを超えない。
        let count = 2_000
        let l = (0..<count).map { ($0 / 7) % 2 == 0 ? Float(1) : Float(-1) }
        let r = l.map { -$0 }
        for degrees in stride(from: -180, through: 180, by: 15) {
            let out = run(kernel(at: Float(degrees) * .pi / 180), left: l, right: r)
            XCTAssertLessThanOrEqual(out.left.map(abs).max() ?? 9, 1.0001, "azimuth \(degrees)")
            XCTAssertLessThanOrEqual(out.right.map(abs).max() ?? 9, 1.0001, "azimuth \(degrees)")
        }
    }

    // MARK: - 動かしたとき

    func testMovingTurnsGraduallyAndArrives() {
        let k = kernel(at: 0)
        k.targetAzimuth = right
        let block = [Float](repeating: 0, count: 480)   // 10ms
        _ = run(k, left: block, right: block)
        // 10ms では、上限の速さぶん（0.06 ラジアン）しか回らない。
        XCTAssertEqual(k.currentAzimuth, Binaural.maxSlew * 0.01, accuracy: 1e-4)
        for _ in 0..<60 { _ = run(k, left: block, right: block) }
        XCTAssertEqual(k.currentAzimuth, right)
    }

    func testMovingDoesNotClick() {
        // 正面から真うしろまで回す間、出力に段差（プチノイズ）ができないこと。
        let k = kernel(at: 0)
        k.targetAzimuth = 3.0
        let total = 48_000
        let tone = sine(440, count: total)
        // 入力そのものの、隣り合うサンプルの最大の差。
        let inputStep = zip(tone, tone.dropFirst()).map { abs($0 - $1) }.max() ?? 0

        var previousLeft: Float = 0, previousRight: Float = 0
        var worst: Float = 0
        var offset = 0
        while offset < total {
            let slice = Array(tone[offset..<min(offset + 512, total)])
            let out = run(k, left: slice, right: slice)
            for n in 0..<slice.count {
                XCTAssertTrue(out.left[n].isFinite && out.right[n].isFinite)
                worst = max(worst, abs(out.left[n] - previousLeft), abs(out.right[n] - previousRight))
                previousLeft = out.left[n]; previousRight = out.right[n]
            }
            offset += slice.count
        }
        XCTAssertEqual(k.currentAzimuth, 3.0)
        XCTAssertLessThan(worst, inputStep * 1.2)
    }

    func testReturningToFrontDisengagesAndBecomesExact() {
        let k = kernel(at: 0.4)
        k.targetAzimuth = 0
        let block = sine(1_000, count: 512)
        for _ in 0..<40 { _ = run(k, left: block, right: block) }
        XCTAssertEqual(k.currentAzimuth, 0)
        XCTAssertFalse(k.isEngaged)
        // 戻り切ったあとは、通しても入力そのまま。
        let out = run(k, left: block, right: block)
        XCTAssertEqual(out.left, block)
        XCTAssertEqual(out.right, block)
    }

    func testMarkIdleDropsOldSound() {
        let k = kernel(at: right)
        let loud = [Float](repeating: 1, count: 256)
        _ = run(k, left: loud, right: loud)
        // 通さない周期を挟んだら、前の音の残りを次へ持ち越さない。
        k.markIdle()
        let silence = [Float](repeating: 0, count: 256)
        let out = run(k, left: silence, right: silence)
        XCTAssertEqual(out.left.map(abs).max() ?? 1, 0)
        XCTAssertEqual(out.right.map(abs).max() ?? 1, 0)
    }

    func testInterleavedStrideMatchesSeparateBuffers() {
        let l = sine(700, count: 300)
        let r = sine(1_100, count: 300, amplitude: 0.3)
        let separate = run(kernel(at: -1.1), left: l, right: r)

        var input = [Float](repeating: 0, count: 600)
        for n in 0..<300 { input[2 * n] = l[n]; input[2 * n + 1] = r[n] }
        var output = [Float](repeating: 0, count: 600)
        let k = kernel(at: -1.1)
        input.withUnsafeBufferPointer { i in
            output.withUnsafeMutableBufferPointer { o in
                k.process(inLeft: i.baseAddress!, inRight: i.baseAddress! + 1,
                          outLeft: o.baseAddress!, outRight: o.baseAddress! + 1,
                          stride: 2, frames: 300)
            }
        }
        for n in 0..<300 {
            XCTAssertEqual(output[2 * n], separate.left[n])
            XCTAssertEqual(output[2 * n + 1], separate.right[n])
        }
    }

    func testSilenceSettlesToExactZero() {
        // 音が止んだあと、内部の状態が限りなく小さい値のまま残り続けないこと。
        let k = kernel(at: right)
        _ = run(k, left: sine(500, count: 512), right: sine(500, count: 512))
        let silence = [Float](repeating: 0, count: 4_096)
        var last: (left: [Float], right: [Float]) = ([], [])
        for _ in 0..<40 { last = run(k, left: silence, right: silence) }
        XCTAssertEqual(last.left.map(abs).max() ?? 1, 0)
        XCTAssertEqual(last.right.map(abs).max() ?? 1, 0)
    }
}
