// Modified for MacBasilisk V3X by liuru96 on 2026-12-22.
import XCTest
@testable import MacRazer

final class ChineseDisplayTests: XCTestCase {
    func testChineseNamesKeepStoredValues() {
        XCTAssertEqual(LightingEffect(rawValue: "Static")?.displayName, "常亮")
        XCTAssertEqual(LightingEffect.breathing.rawValue, "Breathing")
        XCTAssertEqual(ChineseDisplay.label("Copy  ⌘C"), "复制  ⌘C")
        XCTAssertEqual(ChineseDisplay.label("Button 6"), "按键 6")
        XCTAssertEqual(ChineseDisplay.label("Gesture (MacRazer)"), "手势 (MacRazer)")
    }
    func testGestureHelp() {
        let help = ChineseDisplay.help(RemapView.gestureEditorExplanation(longPress: true, followsPointer: true))
        XCTAssertTrue(help.contains("短按即可单击"))
        XCTAssertFalse(help.contains("Hold"))
    }
}
