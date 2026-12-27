// SPDX-License-Identifier: GPL-2.0-or-later
import XCTest
@testable import MacRazer

final class BasiliskBatteryTests: XCTestCase {
    func testBluetooth() {
        XCTAssertEqual(BasiliskBattery(rawValue: 0x00BA)?.subtitle, "新 AA 电池 · 官方最长 535 小时")
    }
    func testReceiver() {
        XCTAssertEqual(BasiliskBattery(rawValue: 0x00B9)?.subtitle, "新 AA 电池 · 官方最长 285 小时")
    }
    func testOtherMouse() {
        XCTAssertNil(BasiliskBattery(rawValue: 0))
    }
}

final class BasiliskUsageTests: XCTestCase {
    private func series(_ minutes: Int, _ pct: Int, starting: Int = 0) -> [BatterySample] {
        (starting...starting + minutes).map {
            BatterySample(t: Date(timeIntervalSinceReferenceDate: Double($0) * 60), pct: pct)
        }
    }

    func testPersonalBaselineAndRounding() throws {
        let samples = series(818, 98) + series(818, 97, starting: 819)
        let usage = try XCTUnwrap(BasiliskUsage(samples))
        XCTAssertNil(usage.projection(fromFull: false))
        let prediction = try XCTUnwrap(usage.projection(fromFull: true))
        XCTAssertEqual(prediction.remaining, 1637.0 / 60 * 97 / 3, accuracy: 0.001)
        XCTAssertEqual(prediction.remainingLabel, "约 880 小时")
    }

    func testOfflineTimeAndBriefWakeSpikes() throws {
        let samples = series(60,100) + series(60,96,starting:3000) + series(1,100,starting:3061)
        let usage = try XCTUnwrap(BasiliskUsage(samples))
        XCTAssertEqual(usage.currentPercent, 96)
        XCTAssertEqual(usage.onlineHours, 122.0 / 60, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(usage.projection(fromFull: false)).remaining, 48.8, accuracy: 0.001)
    }

    func testNoEstimateWithoutEvidence() {
        XCTAssertNil(BasiliskUsage([]))
        XCTAssertNil(BasiliskUsage(series(30,96))?.projection(fromFull:true))
        XCTAssertNil(BasiliskUsage(series(100,99))?.projection(fromFull:true))
        XCTAssertNil(BasiliskUsage(series(100,100))?.projection(fromFull:false))
        XCTAssertNil(BasiliskUsage(series(100,101)))
        XCTAssertNil(BasiliskUsage(series(30,90) + series(30,85)))
    }

    func testNewWindowDoesNotCountPreviousCell() throws {
        let usage = try XCTUnwrap(BasiliskUsage(series(60,80) + series(60,75,starting:61)))
        XCTAssertEqual(try XCTUnwrap(usage.projection(fromFull:false)).remaining, 30.25, accuracy:0.001)
    }
}
