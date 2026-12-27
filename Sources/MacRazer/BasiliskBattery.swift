// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation

// Razer's ratings for one fresh AA, not a percentage-to-runtime conversion.
// https://www.razer.com/eu-en/gaming-mice/razer-basilisk-v3-x-hyperspeed?page=tech-specs
enum BasiliskBattery: Int {
    case bluetooth = 0x00BA
    case receiver = 0x00B9

    var hours: Int { self == .bluetooth ? 535 : 285 }
    var subtitle: String { "新 AA 电池 · 官方最长 \(hours) 小时" }
}

extension MouseController {
    var basiliskBattery: BasiliskBattery? {
        let pid = deviceID ?? (connected ? nil : lastBatterySnapshot?.productID)
        return pid.flatMap(BasiliskBattery.init(rawValue:))
    }
}

/// Observed connection time, including idle time within short intervals.
/// Always use the original per-device samples, never the chart's reduced point set.
struct BasiliskUsage: Equatable {
    let started: Date
    let firstPercent: Int
    let currentPercent: Int
    let onlineHours: Double

    init?(_ samples: [BatterySample]) {
        guard let first = samples.first, samples.count >= 5 else { return nil }
        var elapsed: TimeInterval = 0
        var previous = first.t
        for sample in samples {
            let gap = sample.t.timeIntervalSince(previous)
            guard (0...100).contains(sample.pct), gap >= 0 else { return nil }
            if gap <= BatteryHistory.observationGap { elapsed += gap }
            previous = sample.t
        }
        started = first.t
        firstPercent = first.pct
        // Waking up can briefly report 100% for one or two polls.
        currentPercent = samples.suffix(5).map(\.pct).sorted()[2]
        onlineHours = elapsed / 3600
    }

    func projection(fromFull: Bool) -> Projection? {
        let drop = (fromFull ? 100 : firstPercent) - currentPercent
        guard onlineHours >= 1, drop >= 3 else { return nil }
        return Projection(hoursPerPoint: onlineHours / Double(drop), percent: currentPercent)
    }

    struct Projection {
        let hoursPerPoint: Double
        let percent: Int
        var remaining: Double { hoursPerPoint * Double(percent) }
        var remainingLabel: String {
            if percent == 0 { return "0 小时" }
            if remaining < 1 { return "不足 1 小时" }
            let step = remaining >= 100 ? 10.0 : 1.0
            return "约 \(Int((remaining / step).rounded() * step)) 小时"
        }
    }
}

extension MouseController {
    // A manually specified fresh AA belongs to just this mouse and history window.
    private var fullStartKey: String? {
        (deviceKey ?? lastBatterySnapshot?.deviceKey).map { "basiliskFullStart-" + $0 }
    }

    var assumesFreshAA: Bool {
        get {
            guard let key = fullStartKey, let usage = basiliskUsage,
                  let saved = UserDefaults.standard.object(forKey: key) as? Double else { return false }
            return saved == usage.started.timeIntervalSinceReferenceDate.rounded(.down)
        }
        set {
            guard let key = fullStartKey, let usage = basiliskUsage else { return }
            objectWillChange.send()
            if newValue {
                UserDefaults.standard.set(usage.started.timeIntervalSinceReferenceDate.rounded(.down), forKey: key)
            } else {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
    }

    var basiliskProjection: BasiliskUsage.Projection? {
        guard connected, !charging, basiliskBattery != nil, let usage = basiliskUsage,
              batteryPercent == usage.currentPercent else { return nil }
        return usage.projection(fromFull: assumesFreshAA)
    }
}
