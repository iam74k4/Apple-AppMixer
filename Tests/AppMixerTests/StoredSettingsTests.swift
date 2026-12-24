import XCTest
@testable import AppMixer

final class StoredSettingsTests: XCTestCase {

    func testRoundTripKeepsBalance() throws {
        var stored = StoredSettings(outputDeviceUID: "dev-1")
        stored.perDevice["dev-1"] = DeviceVolume(volume: 0.4, muted: true, balance: -0.3)
        stored.lastKnown = DeviceVolume(volume: 0.7, muted: false, balance: 0.2)

        let data = try JSONEncoder().encode(stored)
        let decoded = try JSONDecoder().decode(StoredSettings.self, from: data)
        XCTAssertEqual(decoded, stored)
        XCTAssertEqual(decoded.version, 3)
        XCTAssertFalse(decoded.isNewerThanSupported)
    }

    func testRoundTripKeepsAzimuth() throws {
        var stored = StoredSettings()
        stored.perDevice["dev-1"] = DeviceVolume(volume: 0.6, muted: false, balance: 0, azimuth: 1.25)
        stored.lastKnown = DeviceVolume(volume: 0.6, muted: false, balance: 0.1, azimuth: -2.5)

        let data = try JSONEncoder().encode(stored)
        let decoded = try JSONDecoder().decode(StoredSettings.self, from: data)
        XCTAssertEqual(decoded, stored)
        XCTAssertEqual(decoded.perDevice["dev-1"]?.azimuth ?? 9, 1.25, accuracy: 1e-6)
        XCTAssertEqual(decoded.lastKnown?.azimuth ?? 9, -2.5, accuracy: 1e-6)
    }

    func testVersion2WithoutAzimuthReadsAsFront() throws {
        // 1.1〜1.2 が書いた形。azimuth が無い。
        let json = """
        {"version":2,"outputDeviceUID":null,
         "perDevice":{"dev-1":{"volume":0.5,"muted":false,"balance":-0.3}},
         "lastKnown":{"volume":0.5,"muted":false,"balance":-0.3}}
        """
        let decoded = try JSONDecoder().decode(StoredSettings.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.version, 2)
        XCTAssertEqual(decoded.perDevice["dev-1"],
                       DeviceVolume(volume: 0.5, muted: false, balance: -0.3, azimuth: 0))
        XCTAssertEqual(decoded.lastKnown?.azimuth, 0)
        XCTAssertFalse(decoded.isNewerThanSupported)
    }

    func testOutOfRangeAzimuthIsReadAsTheSameDirection() throws {
        // 1 周と少し（2π + 0.5）は、0.5 と同じ向き。
        let json = """
        {"version":3,"perDevice":{"d":{"volume":1,"muted":false,"balance":0,"azimuth":6.78318531}}}
        """
        let decoded = try JSONDecoder().decode(StoredSettings.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.perDevice["d"]?.azimuth ?? 9, 0.5, accuracy: 1e-4)
    }

    func testLegacyVersion1WithoutBalanceReadsAsCentered() throws {
        // 1.0.x が書いた形。balance が無い。
        let json = """
        {"version":1,"outputDeviceUID":null,
         "perDevice":{"dev-1":{"volume":0.5,"muted":false}},
         "lastKnown":{"volume":0.5,"muted":false}}
        """
        let decoded = try JSONDecoder().decode(StoredSettings.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.version, 1)
        XCTAssertEqual(decoded.perDevice["dev-1"], DeviceVolume(volume: 0.5, muted: false, balance: 0))
        XCTAssertEqual(decoded.lastKnown?.balance, 0)
        XCTAssertFalse(decoded.isNewerThanSupported)
    }

    func testMissingVersionAndFieldsFallBackToDefaults() throws {
        let decoded = try JSONDecoder().decode(StoredSettings.self, from: Data("{}".utf8))
        XCTAssertEqual(decoded.version, 0)
        XCTAssertNil(decoded.outputDeviceUID)
        XCTAssertTrue(decoded.perDevice.isEmpty)
        XCTAssertNil(decoded.lastKnown)
    }

    func testNewerVersionIsReadableButMarkedForeign() throws {
        let json = """
        {"version":99,"perDevice":{"d":{"volume":0.1,"muted":true,"balance":1,"future":"x"}}}
        """
        let decoded = try JSONDecoder().decode(StoredSettings.self, from: Data(json.utf8))
        XCTAssertTrue(decoded.isNewerThanSupported)
        XCTAssertEqual(decoded.perDevice["d"]?.volume, 0.1)
        XCTAssertEqual(decoded.perDevice["d"]?.balance, 1)
    }

    func testEncodedFormStaysReadableByVersion1Readers() throws {
        // 1.0.x は volume / muted だけを読む。balance や azimuth が増えてもそれらは同じ場所にある。
        var stored = StoredSettings()
        stored.perDevice["d"] = DeviceVolume(volume: 0.25, muted: false, balance: 0.5)
        let data = try JSONEncoder().encode(stored)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let perDevice = try XCTUnwrap(object["perDevice"] as? [String: [String: Any]])
        XCTAssertEqual(perDevice["d"]?["volume"] as? Double ?? -1, 0.25, accuracy: 1e-6)
        XCTAssertEqual(perDevice["d"]?["muted"] as? Bool, false)
        XCTAssertEqual(perDevice["d"]?["balance"] as? Double ?? -1, 0.5, accuracy: 1e-6)
        XCTAssertEqual(object["version"] as? Int, 3)
    }
}
