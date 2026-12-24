import XCTest
@testable import AppMixer

/// 配置画面の座標と、音量・方向の対応。
final class StageTests: XCTestCase {

    private let near = Stage.nearRadius

    // MARK: - 距離と音量

    func testRadiusGrowsAsVolumeFalls() {
        XCTAssertEqual(Stage.radius(forVolume: 1), near, accuracy: 1e-9)
        XCTAssertEqual(Stage.radius(forVolume: 0), 1, accuracy: 1e-9)
        XCTAssertEqual(Stage.radius(forVolume: 0.5), (near + 1) / 2, accuracy: 1e-6)
        // 範囲の外は端に収める。
        XCTAssertEqual(Stage.radius(forVolume: 2), near, accuracy: 1e-9)
        XCTAssertEqual(Stage.radius(forVolume: -1), 1, accuracy: 1e-9)
    }

    func testVolumeRoundTripsThroughRadius() {
        for volume: Float in [0, 0.1, 0.25, 0.5, 0.8, 1] {
            XCTAssertEqual(Stage.volume(atRadius: Stage.radius(forVolume: volume)), volume, accuracy: 1e-5)
        }
    }

    func testInsideNearRingIsFullVolumeAndOutsideIsSilent() {
        XCTAssertEqual(Stage.volume(atRadius: 0), 1)
        XCTAssertEqual(Stage.volume(atRadius: near / 2), 1)
        XCTAssertEqual(Stage.volume(atRadius: 1.4), 0)
    }

    func testVolumeSnapsAtBothEnds() {
        // 外周のすぐ内側、100% の輪のすぐ外側は、端の値に吸着する。
        XCTAssertEqual(Stage.volume(atRadius: 0.995), 0)
        XCTAssertEqual(Stage.volume(atRadius: near + 0.005), 1)
        XCTAssertEqual(Stage.volume(atRadius: (near + 1) / 2), 0.5, accuracy: 1e-5)
    }

    // MARK: - 位置と方向

    func testFrontIsUp() {
        let front = Stage.point(volume: 1, azimuth: 0)
        XCTAssertEqual(front.x, 0, accuracy: 1e-9)
        XCTAssertEqual(front.y, -near, accuracy: 1e-9)

        let right = Stage.point(volume: 0, azimuth: .pi / 2)
        XCTAssertEqual(right.x, 1, accuracy: 1e-6)
        XCTAssertEqual(right.y, 0, accuracy: 1e-6)

        let behind = Stage.point(volume: 0.5, azimuth: .pi)
        XCTAssertEqual(behind.x, 0, accuracy: 1e-6)
        XCTAssertGreaterThan(behind.y, 0)
    }

    func testPlacementRoundTripsThroughPoint() {
        let cases: [(Float, Float)] = [(0.8, 0.5), (0.3, -1.2), (0.6, 2.5), (0.5, -3.0), (1, .pi / 2)]
        for (volume, azimuth) in cases {
            let placement = Stage.placement(at: Stage.point(volume: volume, azimuth: azimuth))
            XCTAssertEqual(placement.volume, volume, accuracy: 1e-4)
            XCTAssertEqual(placement.azimuth, azimuth, accuracy: 1e-4)
        }
    }

    func testPlacementSnapsNearFrontToExactFront() {
        // 正面は加工しない位置。少しのずれは正面にする。
        let almost = Stage.placement(at: Stage.point(volume: 0.7, azimuth: 0.05))
        XCTAssertEqual(almost.azimuth, 0)
        let other = Stage.placement(at: Stage.point(volume: 0.7, azimuth: -0.05))
        XCTAssertEqual(other.azimuth, 0)
        // 吸着の幅を超えれば、そのままの向き。
        let off = Stage.placement(at: Stage.point(volume: 0.7, azimuth: 0.2))
        XCTAssertEqual(off.azimuth, 0.2, accuracy: 1e-4)
    }

    func testPlacementOnTopOfHeadIsFrontAtFullVolume() {
        let placement = Stage.placement(at: CGPoint(x: 0.001, y: 0.001))
        XCTAssertEqual(placement, Stage.Placement(volume: 1, azimuth: 0))
    }

    func testPlacementOutsideTheStageIsSilentButKeepsDirection() {
        let placement = Stage.placement(at: CGPoint(x: -3, y: 0))
        XCTAssertEqual(placement.volume, 0)
        XCTAssertEqual(placement.azimuth, -.pi / 2, accuracy: 1e-5)
    }

    func testPlacementStraightBehindStaysInRange() {
        let placement = Stage.placement(at: CGPoint(x: 0, y: 0.6))
        XCTAssertEqual(abs(placement.azimuth), .pi, accuracy: 1e-5)
        XCTAssertLessThanOrEqual(placement.azimuth, .pi)
    }

    func testMovedAddsTranslationInStageUnits() {
        let start = CGPoint(x: 0.1, y: -0.3)
        // 押しただけ（移動量 0）では動かない。
        XCTAssertEqual(Stage.moved(from: start, translation: .zero, radius: 130), start)
        let moved = Stage.moved(from: start, translation: CGSize(width: 65, height: -13), radius: 130)
        XCTAssertEqual(moved.x, 0.6, accuracy: 1e-9)
        XCTAssertEqual(moved.y, -0.4, accuracy: 1e-9)
        // 半径が決まらないうちは動かさない。
        XCTAssertEqual(Stage.moved(from: start, translation: CGSize(width: 5, height: 5), radius: 0), start)
    }

    // MARK: - 文言

    func testDirectionLabel() {
        XCTAssertEqual(Stage.directionLabel(0), "正面")
        XCTAssertEqual(Stage.directionLabel(0.05), "正面")
        XCTAssertEqual(Stage.directionLabel(.pi), "真うしろ")
        XCTAssertEqual(Stage.directionLabel(-.pi), "真うしろ")
        XCTAssertEqual(Stage.directionLabel(40 * .pi / 180), "右 40°")
        XCTAssertEqual(Stage.directionLabel(-40 * .pi / 180), "左 40°")
        XCTAssertEqual(Stage.directionLabel(.pi / 2), "右 90°")
        XCTAssertEqual(Stage.directionLabel(130 * .pi / 180), "右うしろ 130°")
        XCTAssertEqual(Stage.directionLabel(-130 * .pi / 180), "左うしろ 130°")
    }

    // MARK: - 重なりをほどく

    func testSpreadLeavesDistantPointsAlone() {
        let points = [CGPoint(x: 0, y: -0.5), CGPoint(x: 0.6, y: 0), CGPoint(x: -0.4, y: 0.4)]
        XCTAssertEqual(Stage.spread(points, spacing: 0.15), points)
        XCTAssertEqual(Stage.spread([points[0]], spacing: 0.15), [points[0]])
        XCTAssertEqual(Stage.spread([], spacing: 0.15), [])
    }

    func testSpreadFansStackedFrontPointsSideways() {
        // 何も動かしていないアプリ 3 つ。すべて正面・100% の同じ点にある。
        let front = Stage.point(volume: 1, azimuth: 0)
        let shown = Stage.spread([front, front, front], spacing: 0.15)
        // 並びの順に、左から右へ等間隔。高さは変えない。
        XCTAssertEqual(shown[0].x, -0.15, accuracy: 1e-9)
        XCTAssertEqual(shown[1].x, 0, accuracy: 1e-9)
        XCTAssertEqual(shown[2].x, 0.15, accuracy: 1e-9)
        for point in shown { XCTAssertEqual(point.y, front.y, accuracy: 1e-9) }
    }

    func testSpreadKeepsGroupCenteredOnTruePosition() {
        let a = CGPoint(x: 0.5, y: 0), b = CGPoint(x: 0.5, y: 0)
        let shown = Stage.spread([a, b], spacing: 0.2)
        XCTAssertEqual((shown[0].x + shown[1].x) / 2, 0.5, accuracy: 1e-9)
        XCTAssertEqual((shown[0].y + shown[1].y) / 2, 0, accuracy: 1e-9)
        // 真横では、輪に沿う向き（上下）に分かれる。
        XCTAssertEqual(abs(shown[0].y - shown[1].y), 0.2, accuracy: 1e-9)
        XCTAssertEqual(shown[0].x, 0.5, accuracy: 1e-9)
    }

    func testSpreadSeparatesEveryPairByAtLeastSpacing() {
        let front = Stage.point(volume: 1, azimuth: 0)
        let shown = Stage.spread(Array(repeating: front, count: 5), spacing: 0.12)
        for i in 0..<5 {
            for j in (i + 1)..<5 {
                let distance = hypot(shown[i].x - shown[j].x, shown[i].y - shown[j].y)
                XCTAssertGreaterThanOrEqual(distance, 0.12 - 1e-9)
            }
        }
    }

    func testSpreadDoesNotMoveTheHeldPoint() {
        // 掴んでいるアイコンは手の下から逃がさず、まとまりにも入れない。
        let front = Stage.point(volume: 1, azimuth: 0)
        let shown = Stage.spread([front, front, front], spacing: 0.15, fixed: 1)
        XCTAssertEqual(shown[1], front)
        XCTAssertEqual(shown[0].x, -0.075, accuracy: 1e-9)
        XCTAssertEqual(shown[2].x, 0.075, accuracy: 1e-9)
    }

    func testSpreadOnlyTouchesTheCrowdedGroup() {
        let front = Stage.point(volume: 1, azimuth: 0)
        let far = CGPoint(x: 0, y: 0.8)
        let shown = Stage.spread([front, far, front], spacing: 0.15)
        XCTAssertEqual(shown[1], far)
        XCTAssertNotEqual(shown[0], front)
        XCTAssertNotEqual(shown[2], front)
    }
}
