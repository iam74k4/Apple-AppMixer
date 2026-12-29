import XCTest
@testable import Mixaround

/// 名前を AppMixer から Mixaround に変えたときの決まり。
/// 見える名前は新しいもの、使っている人の設定と更新をつなぐ ID は前のものにする。
final class AppNameTests: XCTestCase {

    private var root: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    private func infoPlist() throws -> [String: Any] {
        let data = try Data(contentsOf: root.appendingPathComponent("bundle/Info.plist"))
        return try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
    }

    func testVisibleNameIsMixaround() throws {
        let plist = try infoPlist()
        XCTAssertEqual(plist["CFBundleName"] as? String, "Mixaround")
        XCTAssertEqual(plist["CFBundleDisplayName"] as? String, "Mixaround")
        XCTAssertEqual(plist["CFBundleExecutable"] as? String, "Mixaround")
    }

    func testBundleIdentifierStaysSoUpdatesReachExistingUsers() throws {
        XCTAssertEqual(try infoPlist()["CFBundleIdentifier"] as? String, "com.iam74k4.AppMixer")
    }

    func testStorageKeysStaySoSettingsSurviveTheRename() {
        XCTAssertEqual(MixerModel.settingKeyPrefix, "appmixer.setting.")
        XCTAssertEqual(MixerModel.duckingEnabledKey, "appmixer.ducking.enabled")
        XCTAssertEqual(MixerModel.duckLevelKey, "appmixer.ducking.level")
        XCTAssertEqual(MixerModel.duckMicKey, "appmixer.ducking.microphone")
        XCTAssertEqual(MixerModel.requestedPermissionKey, "appmixer.permission.requested")
        XCTAssertEqual(MixerModel.reviewPromptKey, "appmixer.review.prompt")
    }

    func testTranslationsDoNotShowTheOldName() throws {
        let bundle = root.appendingPathComponent("bundle")
        for path in ["en.lproj/Localizable.strings", "en.lproj/InfoPlist.strings", "ja.lproj/Localizable.strings"] {
            let text = try String(contentsOf: bundle.appendingPathComponent(path), encoding: .utf8)
            XCTAssertFalse(text.contains("AppMixer"), "\(path) に前の名前が残っている")
        }
    }

    func testOwnAggregateDevicesAreRecognizedByName() {
        XCTAssertTrue(AudioDeviceEnumerator.isOwnAggregate(name: AudioDeviceEnumerator.ownAggregateNamePrefix + "1A2B3C4D"))
        XCTAssertFalse(AudioDeviceEnumerator.isOwnAggregate(name: "MacBook Air Speakers"))
    }
}
