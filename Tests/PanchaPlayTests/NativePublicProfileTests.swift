import Foundation
import XCTest
@testable import PanchaPlay

final class NativePublicProfileTests: XCTestCase {
    private func profileData() throws -> Data {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try Data(contentsOf: root.appendingPathComponent("config/release-profiles.json"))
    }

    func testActualSharedProfileMatchesAllSevenNativeRoutesAndBands() throws {
        XCTAssertTrue(NativePublicProfile.isAdmitted(data: try profileData()))
        XCTAssertFalse(NativePublicProfile.isAdmitted(data: Data()))
    }

    func testPublicOptionalFeaturesFailClosedWithoutChangingDevProfile() throws {
        let data = try profileData()
        let source = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var manifest = source
        let original = try XCTUnwrap(manifest["public"] as? [String: Bool])
        for key in original.keys {
            var capabilities = original
            capabilities[key] = !capabilities[key]!
            manifest["public"] = capabilities
            XCTAssertFalse(NativePublicProfile.isAdmitted(data: try JSONSerialization.data(withJSONObject: manifest)), key)
        }
        var future = original; future["newCapability"] = false
        manifest["public"] = future
        XCTAssertFalse(NativePublicProfile.isAdmitted(data: try JSONSerialization.data(withJSONObject: manifest)))
        manifest = source
        manifest["public"] = nil
        XCTAssertFalse(NativePublicProfile.isAdmitted(data: try JSONSerialization.data(withJSONObject: manifest)))
        let dev = try XCTUnwrap(source["internalDev"] as? [String: Bool])
        XCTAssertEqual(dev["daily"], true)
    }

    func testRouteAndBandDriftFailClosed() throws {
        let source = try XCTUnwrap(JSONSerialization.jsonObject(with: profileData()) as? [String: Any])
        let original = try XCTUnwrap(source["publicPractice"] as? [String: [String]])
        var manifest = source
        for family in original.keys {
            var bands = original
            bands.removeValue(forKey: family)
            manifest["publicPractice"] = bands
            XCTAssertFalse(NativePublicProfile.isAdmitted(data: try JSONSerialization.data(withJSONObject: manifest)), family)
            bands = original; bands[family]?.append("expert")
            manifest["publicPractice"] = bands
            XCTAssertFalse(NativePublicProfile.isAdmitted(data: try JSONSerialization.data(withJSONObject: manifest)), family)
        }
        manifest = source
        manifest["schemaVersion"] = 2
        XCTAssertFalse(NativePublicProfile.isAdmitted(data: try JSONSerialization.data(withJSONObject: manifest)))
    }
}
