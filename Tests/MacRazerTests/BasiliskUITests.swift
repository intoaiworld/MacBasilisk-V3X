// Modified for MacBasilisk V3X by liuru96 on 2026-12-22.
import XCTest
@testable import MacRazer

final class BasiliskUITests: XCTestCase {
    func testForkEndpointsAndPackaging() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("Packaging/Info.plist"))
        let info = try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        XCTAssertEqual(info["CFBundleIdentifier"] as? String, "io.github.liuru96.macbasilisk-v3x")
        XCTAssertEqual(info["MacBasiliskCustomBuild"] as? Bool, true)
        XCTAssertNil(info["MacRazerWorkerURL"])
        XCTAssertEqual(ProjectLinks.releasesAPI.path, "/repos/intoaiworld/MacBasilisk-V3X/releases")
        XCTAssertEqual(ProjectLinks.site.absoluteString, "https://intoaiworld.github.io/MacBasilisk-V3X/")
        XCTAssertEqual(ProjectLinks.latestRelease.path, "/intoaiworld/MacBasilisk-V3X/releases")
        XCTAssertEqual(ProjectLinks.privacy.host, "github.com")
        XCTAssertEqual(ProjectLinks.privacy.path, "/intoaiworld/MacBasilisk-V3X/blob/master/PRIVACY.md")
        XCTAssertEqual(ProjectLinks.issues.path, "/intoaiworld/MacBasilisk-V3X/issues")
    }

    @MainActor func testMenuMark() {
        let mark = MenuBarIcon.basilisk()
        XCTAssertTrue(mark.isTemplate)
        XCTAssertEqual(mark.size.width,21)
        XCTAssertEqual(mark.size.height,21)
    }
    @MainActor func testDiagrams() {
        for pose in BasiliskPhoto.allCases {
            XCTAssertGreaterThan(BasiliskPhoto.photos[pose]?.size.width ?? 0,400)
        }
    }
    @MainActor func testPhysicalAssignments() {
        let map = BasiliskMap(selection:.constant(4))
        XCTAssertEqual(map.spots.map(\.id), [4,3,5])
        XCTAssertEqual(ButtonRemapper.dpiButton,-1)
        XCTAssertEqual(ButtonRemapper.label(for:3),"Back (4)")
        XCTAssertEqual(ButtonRemapper.label(for:4),"Forward (5)")
    }
}
