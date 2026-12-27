// SPDX-License-Identifier: GPL-2.0-or-later
// Modified for MacBasilisk V3X by liuru96 on 2026-12-22.
// Part of MacRazer, a control app for Razer mice on macOS. See LICENSE and NOTICE.md.

import SwiftUI
import Charts

/// Battery usage sub-page: the current discharge curve, derived stats, and a cross-charge
/// trend chart. Reads only the `@Published` snapshots `MouseController` republishes on the
/// main queue (`batterySamples`, `pastCycles`, etc.) — never the underlying history objects,
/// which are owned and mutated on the `io` queue.
struct UsageGraphView: View {
    @ObservedObject var controller: MouseController
    var onBack: () -> Void

    /// Sample/cycle currently under the pointer, used to draw the hover tooltip on each chart.
    @State private var hoveredSample: BatterySample?
    @State private var hoveredCycle: ChargeCycleSummary?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                BackButton(action: onBack)
                Text("电量使用情况").font(.system(size: 16, weight: .semibold))
                Spacer()
            }
            currentCycleChart
            statsCard
            if controller.basiliskBattery == nil { trendChart }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
    }

    // MARK: Current-cycle chart

    /// What the chart actually draws: the previous charge's curve (dimmed context) followed
    /// by the current one. Hover snapping and the "enough data" check run over this same
    /// set, so everything visible is hoverable.
    private var displaySamples: [BatterySample] {
        controller.previousCycleSamples + controller.batterySamples
    }

    private var currentCycleChart: some View {
        card {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    sectionLabel(controller.basiliskBattery == nil ? "本次充电后" : "电量变化", "battery.75")
                    Spacer()
                    // Fixed slot next to the label, not anchored to the hovered point — an
                    // annotation positioned at the mark can overflow the chart's fixed-height
                    // frame and grow the enclosing card, which reads as the whole view jumping.
                    if let hovered = hoveredSample {
                        hoverLabel("\(hovered.pct)% · \(Self.hoverDateFormatter.string(from: hovered.t))")
                    } else if controller.charging {
                        // The chart keeps showing the previous charge while docked — say
                        // why it isn't moving.
                        Text("充电中，已暂停记录")
                            .font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                }
                .frame(height: headerRowHeight)
                if displaySamples.count < 4 {
                    placeholder(controller.charging ? "充电中，已暂停记录用电情况" : "正在收集数据…")
                } else {
                    Chart {
                        // The previous charge, one flat dimmed series behind the live one
                        // (~2 charges of context so a recharge doesn't blank the chart).
                        // Sharing the level bands' by:-value mechanism keeps it a separate
                        // series, so it can't draw a connecting line across the charge gap.
                        ForEach(controller.previousCycleSamples, id: \.t) { sample in
                            LineMark(x: .value("时间", sample.t), y: .value("电池", sample.pct))
                                .foregroundStyle(by: .value("电量", Self.previousBand))
                                .interpolationMethod(.monotone)
                        }
                        ForEach(controller.batterySamples, id: \.t) { sample in
                            // Colored like the battery bar/gauge on the main page
                            // (low/mid/full). A plain per-point `.foregroundStyle(Color)`
                            // doesn't segment a LineMark in Swift Charts — every point ends
                            // up resolving to one style for the whole line.
                            // `foregroundStyle(by:)` + a matching `chartForegroundStyleScale`
                            // is what actually splits it into colored segments by value.
                            LineMark(x: .value("时间", sample.t), y: .value("电池", sample.pct))
                                .foregroundStyle(by: .value("电量", Self.levelBand(sample.pct)))
                                .interpolationMethod(.monotone)
                        }
                        if let hovered = hoveredSample {
                            RuleMark(x: .value("时间", hovered.t))
                                .foregroundStyle(.secondary.opacity(0.25))
                            PointMark(x: .value("时间", hovered.t), y: .value("电池", hovered.pct))
                                .foregroundStyle(isPreviousCycle(hovered) ? Self.previousColor : batteryLevelColor(forPercent: hovered.pct))
                                .symbolSize(50)
                        }
                    }
                    .chartForegroundStyleScale([
                        Self.lowBand: Color.batteryLow, Self.midBand: Color.batteryMid, Self.fullBand: Color.batteryFull,
                        Self.previousBand: Self.previousColor,
                    ])
                    .chartLegend(.hidden)
                    .chartYScale(domain: 0...100)
                    .chartXAxis { AxisMarks(values: .automatic(desiredCount: 3)) }
                    .chartYAxis { AxisMarks(values: [0, 50, 100]) }
                    .frame(height: 120)
                    .chartOverlay { proxy in
                        GeometryReader { geo in
                            hoverCatcher(proxy: proxy, geo: geo) { date in
                                hoveredSample = displaySamples.min {
                                    abs($0.t.timeIntervalSince(date)) < abs($1.t.timeIntervalSince(date))
                                }
                            } onEnd: {
                                hoveredSample = nil
                            }
                        }
                    }
                    // The published samples are re-decimated on every poll, which can shift
                    // which timestamps survive — re-snap an active hover to the new array so
                    // the marker (matched by exact timestamp above) doesn't vanish and leave
                    // a stale hover pill in the header.
                    .onChangeCompat(of: controller.batterySamples) { _, _ in
                        guard let hovered = hoveredSample else { return }
                        hoveredSample = displaySamples.min {
                            abs($0.t.timeIntervalSince(hovered.t)) < abs($1.t.timeIntervalSince(hovered.t))
                        }
                    }
                }
            }
        }
    }

    /// Both cycles come from the same monotonically-timestamped history, so anything at or
    /// before the previous cycle's last sample belongs to the previous cycle.
    private func isPreviousCycle(_ sample: BatterySample) -> Bool {
        guard let lastPrevious = controller.previousCycleSamples.last else { return false }
        return sample.t <= lastPrevious.t
    }

    // MARK: Level-band coloring (matches the battery bar's low/mid/full thresholds)

    private static let lowBand = "低", midBand = "中", fullBand = "满"
    /// The previous cycle's whole curve maps to this one band → one uniform dimmed line.
    private static let previousBand = "上一次"
    private static let previousColor = Color.gray.opacity(0.55)
    private static func levelBand(_ pct: Int) -> String {
        switch pct {
        case ..<Battery.lowThresholdPercent: return lowBand
        case ..<Battery.midThresholdPercent: return midBand
        default: return fullBand
        }
    }

    // MARK: Stats

    private var statsCard: some View {
        card {
            VStack(alignment: .leading, spacing: 8) {
                if controller.basiliskBattery != nil {
                    if let usage = controller.basiliskUsage, controller.connected {
                        Text("按本机使用情况粗估").font(.headline)
                        if usage.firstPercent < 100 {
                            Toggle("按新电池 100% 起算（首读 \(usage.firstPercent)%）",
                                   isOn: $controller.assumesFreshAA)
                                .toggleStyle(.switch).controlSize(.small).font(.callout)
                        }
                        let start = controller.assumesFreshAA ? 100 : usage.firstPercent
                        statRow("累计在线", String(format: "%.1f 小时", usage.onlineHours))
                        statRow("估算用电量", "\(start)% → \(usage.currentPercent)%")
                        if let projection = controller.basiliskProjection {
                            statRow("每消耗 1% 可用", String(format: "约 %.1f 小时", projection.hoursPerPoint))
                            statRow("剩余在线时间", projection.remainingLabel)
                            Text("在线时长 ÷ 已降百分点 × 当前电量。电量会回升，前期误差较大。")
                                .font(.caption).foregroundStyle(.secondary)
                        } else {
                            Text("累计在线满 1 小时、电量下降至少 3 个百分点且读数稳定后显示估算。")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Text("不计超过 5 分钟的记录间隔。在线时间包含短暂闲置。")
                            .font(.caption).foregroundStyle(.secondary)
                        Divider()
                    }
                    Text("一节新 AA 电池的官方续航").font(.headline)
                    statRow("蓝牙", "最长 \(BasiliskBattery.bluetooth.hours) 小时")
                    statRow("2.4 GHz · 1000 Hz", "最长 \(BasiliskBattery.receiver.hours) 小时")
                    Text("以上为新电池参考值。实际续航受电池、灯光和使用习惯影响。")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    statRow("耗电速度", dischargeRateText)
                    // Periodic so an offline reading's age keeps up, like the popover's subtitle.
                    // idle: only while the usage page is drawn; hourly with the mouse connected.
                    TimelineView(.periodic(from: .now, by: controller.connected ? 3600 : 30)) { _ in
                        statRow("预计剩余时间", remainingText)
                    }
                    statRow("距上次充电", sinceChargeText)
                    statRow("平均每次续航", averageLifeText)
                }
            }
        }
    }

    private var dischargeRateText: String {
        guard let rate = controller.dischargeRatePerHour else { return "—" }
        return String(format: "%.1f%%/小时", rate)
    }

    private var remainingText: String {
        if !controller.connected, let snapshot = controller.lastBatterySnapshot {
            if snapshot.wasCharging { return "上次充电" }
            guard let estimate = snapshot.shortEstimateText else { return "仅有上次读数" }
            let age = LastBatterySnapshot.relativeAgeFormatter.localizedString(for: snapshot.observedAt, relativeTo: Date())
            return "上次：\(ChineseDisplay.duration(estimate)) · \(age)"
        }
        // Same snapshot the battery card reads, so the two displays can't disagree, and the
        // learned discharge-curve estimate applies here too.
        if controller.charging { return "充电中" }
        return controller.lastBatterySnapshot?.shortEstimateText.map(ChineseDisplay.duration) ?? "—"
    }

    private var sinceChargeText: String {
        // While charging, the discharge window is empty (`BatteryHistory.record` doesn't log
        // charge-session samples), so `cycleStartedAt` is nil and would render "—"; name the
        // state instead.
        if controller.charging { return "充电中" }
        guard let start = controller.cycleStartedAt else { return "—" }
        let duration = BatteryHistory.formatDuration(hours: Date().timeIntervalSince(start) / 3600)
        // The cycle starts wherever the last charge (full or partial) left off, not necessarily
        // 100% — show that starting level so the duration isn't read as "since it was full".
        guard let startPct = controller.cycleStartedPercent else { return ChineseDisplay.duration(duration) }
        return "\(ChineseDisplay.duration(duration))（从 \(startPct)% 开始）"
    }

    private var averageLifeText: String {
        guard let avg = controller.averageCycleHours, !controller.pastCycles.isEmpty else {
            return "记录的充电周期不足"
        }
        return "平均 \(ChineseDisplay.duration(BatteryHistory.formatDuration(hours: avg)))（共 \(controller.pastCycles.count) 次）"
    }

    private func statRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(.system(size: 11)).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.system(size: 11, weight: .semibold)).monospacedDigit()
        }
    }

    // MARK: Cross-charge trend chart

    private var trendChart: some View {
        card {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    sectionLabel("历史充电记录", "clock.arrow.circlepath")
                    Spacer()
                    if let hovered = hoveredCycle {
                        hoverLabel("\(ChineseDisplay.duration(BatteryHistory.formatDuration(hours: hovered.duration / 3600))) · \(Self.hoverDateFormatter.string(from: hovered.end))")
                    }
                }
                .frame(height: headerRowHeight)
                if controller.pastCycles.isEmpty {
                    placeholder("暂无完整充电周期记录")
                } else {
                    // Bucketing by day would stack two same-day charges into one bar; use the
                    // exact end timestamp so each cycle gets its own bar.
                    Chart(controller.pastCycles, id: \.start) { cycle in
                        let isHovered = hoveredCycle?.start == cycle.start
                        BarMark(x: .value("充电", cycle.end), y: .value("小时", cycle.duration / 3600))
                            .foregroundStyle(Color.razerGreen.opacity(isHovered ? 1.0 : 0.75))
                    }
                    .chartXAxis { AxisMarks(values: .automatic(desiredCount: 3)) }
                    .frame(height: 100)
                    .chartOverlay { proxy in
                        GeometryReader { geo in
                            hoverCatcher(proxy: proxy, geo: geo) { date in
                                hoveredCycle = controller.pastCycles.min {
                                    abs($0.end.timeIntervalSince(date)) < abs($1.end.timeIntervalSince(date))
                                }
                            } onEnd: {
                                hoveredCycle = nil
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: Shared bits

    private func placeholder(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .center)
    }

    /// Fixed height for each chart's title row, so the hover label appearing/disappearing next
    /// to the section title never changes the row's height and shifts the chart below it.
    private let headerRowHeight: CGFloat = 16

    /// Small pill used by both charts' hover annotations.
    private func hoverLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .monospacedDigit()
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 4))
    }

    /// Transparent hit-test layer over a chart's plot area: tracks the pointer, converts its
    /// position to the chart's x-axis value, and reports it via `onMove` (nil x is ignored,
    /// since `value(atX:)` returns nil outside the plot area's bounds). `onEnd` fires when the
    /// pointer leaves so the caller can clear its hover state.
    private func hoverCatcher(proxy: ChartProxy, geo: GeometryProxy, onMove: @escaping (Date) -> Void, onEnd: @escaping () -> Void) -> some View {
        Rectangle()
            .fill(.clear)
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let location):
                    let origin: CGPoint
                    if #available(macOS 14, *) {
                        guard let plotFrame = proxy.plotFrame else { return }
                        origin = geo[plotFrame].origin
                    } else {
                        // macOS 13 has only the older, non-optional plotAreaFrame.
                        origin = geo[proxy.plotAreaFrame].origin
                    }
                    guard let date: Date = proxy.value(atX: location.x - origin.x) else { return }
                    onMove(date)
                case .ended:
                    onEnd()
                }
            }
    }

    /// Shared by both charts' hover tooltips. A localized template, not a fixed format — a
    /// hardcoded "h:mm a" would show 12-hour AM/PM times in 24-hour locales. Includes the
    /// day *and* the time: a discharge cycle can span ~4 days (bare time is ambiguous), and
    /// two cycles can end on the same day (bare day is ambiguous).
    private static let hoverDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMMd jm")
        return f
    }()
}
