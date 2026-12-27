// SPDX-License-Identifier: GPL-2.0-or-later
import XCTest
import CoreGraphics
@testable import MacRazer

final class RecordingTests: XCTestCase {
    func testStartsInInteractiveVideoSelection() {
        let file = URL(fileURLWithPath: "/tmp/test selection.mov")
        XCTAssertEqual(NativeRecording.arguments(for: file), ["-i", "-U", "-Jvideo", file.path])
    }

    func testSideKeys() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var actions = [RemapAction]()
        let r = ButtonRemapper(defaults: defaults, actionEmitter: { actions.append($0) })
        let shot = try XCTUnwrap(ButtonRemapper.presets.first { $0.id == "screenshot" }?.action)
        r.setMappings([3: .screenRecording, 4: shot])
        func send(_ type: CGEventType, _ time: UInt64, button: UInt32 = 3) {
            let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: .zero,
                                mouseButton: CGMouseButton(rawValue: button)!)!
            event.timestamp = time
            _ = r.handle(type: type, event: event)
        }
        send(.otherMouseDown, 1)
        XCTAssertTrue(actions.isEmpty)
        send(.otherMouseUp, 600_000_000)
        send(.otherMouseDown, 700_000_000)
        send(.otherMouseUp, 800_000_000)
        XCTAssertEqual(actions, [.screenRecording, .screenRecording])
        send(.otherMouseDown, 900_000_000)
        send(.otherMouseUp, 1_500_000_000)
        XCTAssertEqual(actions.last, .keystroke(keyCode: 23, modifiers: 1179648, name: "录屏设置"))
        send(.otherMouseDown, 2_000_000_000)
        r.remappingPaused = true
        r.remappingPaused = false
        send(.otherMouseUp, 2_100_000_000)
        send(.otherMouseDown, 3_000_000_000, button: 4)
        send(.otherMouseUp, 3_100_000_000, button: 4)
        XCTAssertEqual(actions.count, 4)
        XCTAssertEqual(actions.last, shot)
    }

    func testSavedAction() throws {
        let data = try JSONEncoder().encode(RemapAction.screenRecording)
        XCTAssertEqual(try JSONDecoder().decode(RemapAction.self, from: data), .screenRecording)
        XCTAssertEqual(try JSONDecoder().decode(RemapAction.self, from: Data(#"{"screenRecording":{}}"#.utf8)), .screenRecording)
    }
}
