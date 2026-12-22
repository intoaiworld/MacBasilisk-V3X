// SPDX-License-Identifier: GPL-2.0-or-later
// Modified for MacBasilisk V3X by liuru96 on 2026-12-22.
// Part of MacRazer, a control app for Razer mice on macOS. See LICENSE and NOTICE.md.

import SwiftUI

/// The device test window. One screen per step; see `DeviceTestModel` for when each runs.
struct DeviceTestView: View {
    @ObservedObject var model: DeviceTestModel
    var onClose: () -> Void
    /// Skip was pressed on a step the registry still needs; the dialog asks to run it instead.
    @State private var confirmingSkip = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if model.visibleSteps.contains(model.stage) { progress.padding(.bottom, 14) }
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            Divider().padding(.vertical, 12)
            footer
        }
        .padding(20)
        .frame(width: Self.width)
        // The smallest screen: `NSScreen.main` is the one with the focus, so clicking on another
        // screen could resize the window.
        .frame(minHeight: Self.minHeight(screenHeight: NSScreen.screens.map(\.visibleFrame.height).min()))
        .alert("愿意运行这项测试吗？", isPresented: $confirmingSkip) {
            // First, so macOS makes it the alert's default button.
            Button("开始测试") { runCurrentStep() }
            Button("仍然跳过") { model.next() }
            // Esc backs out of the question and leaves the step as it was.
            Button("取消", role: .cancel) {}
        } message: {
            if let feature = DeviceTestFlow.feature(for: model.stage) { Text(Self.skipMessage(for: feature)) }
        }
    }

    static let width: CGFloat = 560

    /// Tall enough for the longest usual screen, Review or the Bluetooth results, so the window
    /// keeps one size from step to step. A longer one still makes the window grow. Less on a
    /// small screen, so the window doesn't start out taller than it.
    nonisolated static func minHeight(screenHeight: CGFloat?) -> CGFloat {
        let usual: CGFloat = 600
        guard let screenHeight else { return usual }
        return max(420, min(usual, screenHeight - 100))
    }

    nonisolated static func skipMessage(for feature: RazerFeature) -> String {
        // "DPI" stays in capitals; "回报率" and "灯光" read mid-sentence.
        let name = switch feature {
        case .dpi: "DPI"
        case .polling: "回报率"
        case .lighting: "灯光"
        default: feature.label
        }
        return "此鼠标尚无\(name)数据，你的测试结果会很有帮助。"
            + "即使没有这项功能也可以测试，应用会记录这一点，"
            + "测试结束后会尝试恢复原设置。"
    }

    /// Skip, or the question first on a step the registry still needs.
    private func skip() {
        if model.skipNeedsConfirming { confirmingSkip = true } else { model.next() }
    }

    /// The Run button's work, and the dialog's Run Test.
    private func runCurrentStep() {
        Task {
            switch model.stage {
            case .dpi: await model.runDPI()
            case .polling: await model.runPolling()
            case .lighting: await model.runLighting()
            default: break
            }
        }
    }

    // MARK: Progress

    /// One segment per test step, matching the "Step 2 of 6" count; Review fills them all.
    private var progress: some View {
        HStack(spacing: 4) {
            ForEach(Array(model.visibleSteps.dropLast().enumerated()), id: \.offset) { _, step in
                Capsule()
                    .fill(step <= model.stage ? Color.razerGreen : Color.primary.opacity(0.15))
                    .frame(height: 4)
            }
        }
    }

    // MARK: Screens

    @ViewBuilder private var content: some View {
        switch model.stage {
        case .intro: intro
        case .permission: permission
        case .bluetooth: bluetooth
        case .dpiButton: dpiButton
        case .identify: identify
        case .battery: battery
        case .dpi: dpi
        case .polling: polling
        case .lighting: lighting
        case .buttons: buttons
        case .sideKeypad: sideKeypad
        case .review: review
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 12) {
            // First: the rest of the intro describes the device the test will run on.
            if !model.devices.isEmpty {
                // On Bluetooth the test can't use the open mouse, so it names none.
                reportWarning(DeviceTestModel.unplugHint(model.devices, testing: model.controller.deviceIsBluetooth
                                                   ? nil : model.controller.deviceName))
            }
            switch model.support {
            case .full where model.checkup:
                tag("完全支持", color: .razerGreenText)
                reportTitle("鼠标功能检查")
                reportNote("此鼠标的各项功能均已验证。本次检查确认它们在你的 Mac 上也能正常使用。约需两分钟，请将鼠标保持开启并放在附近。")
                privacyNotes
            case .full:
                tag("完全支持", color: .razerGreenText)
                reportTitle("\(model.deviceName) 无需测试")
                reportNote("此连接方式下的功能均已验证，没有待测项目。")
                linkCards
                reportNote("仍可重新测试，检查固件更新后是否有功能失效。")
            case .partly(let works, let missing):
                tag("部分支持", color: .batteryMid)
                reportTitle("协助完善对 \(model.deviceName) 的支持")
                card {
                    VStack(spacing: 4) {
                        reportRow("已支持", Self.list(works), color: .razerGreenText)
                        reportRow("待测试", Self.list(missing), color: .batteryMid)
                    }
                }
                if model.onlyOtherLinksConfirm.isEmpty {
                    reportNote("可仅测试未验证的功能。请保持鼠标开启并放在附近。")
                } else {
                    reportNote("蓝牙测试无法验证这些功能，请连接数据线或接收器。")
                }
                linkCards
                privacyNotes
            case .unknown:
                reportTitle("协助适配 \(model.deviceName)")
                reportNote("约需两分钟。请将鼠标放在附近，保持开启并连接数据线或接收器。")
                privacyNotes
            }
            if model.blocker == nil, case .main(let name, usbPlugged: true) = model.bluetoothOffer {
                reportNote("\(name) 已通过蓝牙连接。无需拔出任何设备即可进行蓝牙测试。")
            }
            switch model.blocker {
            case .noMouse?:
                reportWarning("当前未通过数据线或接收器连接雷蛇鼠标，请连接后重新点击“开始”。")
            case .bluetoothOnly(let name)?:
                reportWarning("\(name) 已通过蓝牙连接。完整测试需要接收器或数据线，请切换后重新点击“开始”。也可运行简短的蓝牙测试。")
            case .heldByAnotherApp?:
                reportWarning(HeldByAnotherApp.deviceTestWarning)
            case nil:
                EmptyView()
            }
            // Not while a blocker is up: that one is what stops the test.
            if model.blocker == nil, let detail = RazerSoftwareWarning.deviceTestDetail(model.razerSoftware) {
                WarningBanner(title: RazerSoftwareWarning.deviceTestTitle, detail: detail)
            }
            if model.finishingEarlierTest {
                reportNote("上一次测试正在收尾，请稍后重新开始。")
            }
        }
    }

    private var privacyNotes: some View {
        VStack(alignment: .leading, spacing: 12) {
            card {
                Text("MacBasilisk V3X 会记录鼠标对常用指令的响应，并以只读方式查询其他功能。每一步结束后都会恢复设置，中途停止也一样。")
                    .font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
            }
            reportNote("仅在最后由你选择发送，发送前可查看所有内容。不包含鼠标序列号。")
        }
    }

    /// One card per other link of this mouse that still needs a report.
    @ViewBuilder private var linkCards: some View {
        ForEach(model.linksToTest, id: \.connection) { link in
            card {
                Text(Self.linkText(link))
                    .font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    static func list(_ features: [RazerFeature]) -> String {
        features.map(\.label).joined(separator: ", ")
    }

    /// What to tell the person about another link. Without a row for it, the mouse may not
    /// have that link at all, so the wording starts with "if". From Bluetooth there's no cable
    /// or dongle to unplug first.
    static func linkText(_ link: RazerDevices.LinkToTest, from current: RazerConnection? = nil) -> String {
        if current == .bluetooth, link.connection != .bluetooth {
            let switchStep = link.connection == .wired ? "plug the cable in" : "switch the mouse to its dongle"
            let opening = link.missing.map {
                "On its \(link.connection == .wired ? "cable" : "dongle"), this mouse still needs testing: \(list($0))."
            } ?? (link.connection == .wired
                ? "If your mouse also works on its cable, that hasn't been tested yet."
                : "If your mouse also has a dongle, that hasn't been tested yet.")
            return "\(opening) To help, \(switchStep) and run the test."
        }
        switch (link.connection, link.missing) {
        case (.wired, nil):
            return "If your mouse also works on its cable, that hasn't been tested yet. To help, plug the cable in, unplug the dongle, and run the test."
        case (.wirelessDongle, nil):
            return "If your mouse also has a dongle, that hasn't been tested yet. To help, unplug the cable, switch the mouse to its dongle, and run the test."
        case (.bluetooth, nil):
            return "If your mouse also works over Bluetooth, that hasn't been tested yet. To help, switch it to Bluetooth and run the Bluetooth test."
        case (.wired, let missing?):
            return "On its cable, this mouse still needs testing: \(list(missing)). To help, plug the cable in, unplug the dongle, and run the test."
        case (.wirelessDongle, let missing?):
            return "On its dongle, this mouse still needs testing: \(list(missing)). To help, unplug the cable, switch the mouse to its dongle, and run the test."
        case (.bluetooth, let missing?):
            return "Over Bluetooth, this mouse still needs testing: \(list(missing)). To help, switch it to Bluetooth and run the Bluetooth test."
        }
    }

    private var bluetooth: some View {
        VStack(alignment: .leading, spacing: 10) {
            stepTitle("蓝牙", changes: model.bluetoothChecksRan)
            reportNote(model.bluetoothChecksRan
                ? "What your mouse shares over Bluetooth, and how it took the DPI and lighting checks."
                : "What your mouse shares over Bluetooth, and which of Razer's commands it answers there. This part only reads. macOS may ask you to allow Bluetooth first.")
            if model.running && model.bluetoothChecksRan {
                reportRunning("Watch your mouse: its DPI changes and comes back, then its lights go dark, then red…")
            } else if model.running {
                reportRunning("正在读取鼠标信息…")
            } else if let report = model.report, let bt = report.bluetooth {
                card {
                    VStack(spacing: 4) {
                        reportRow("名称", report.device.name)
                        reportRow("产品编号", String(format: "0x%04X", report.device.productID))
                        reportRow("雷蛇服务", bt.razerService ? "是" : "否")
                        // The report's own reading: Razer's battery read when it answered, else
                        // the standard service, so this shows what will be sent.
                        reportRow("电量", report.battery.data?.percent.map { "\($0)%" } ?? "未知")
                        if let reads = report.capabilities?.reads {
                            reportRow("已回应", "\(reads.filter { $0.answer == .answered }.count) of \(reads.count) reads")
                        }
                        if let table = report.capabilities?.buttonTable, !table.isEmpty {
                            reportRow("按键表", "\(table.count) \(table.count == 1 ? "entry" : "entries")")
                        }
                    }
                }
                if let error = bt.error { reportWarning(error) }
                bluetoothChecks(report)
            }
        }
    }

    /// The offer to check DPI and lighting after the reads, then what they showed.
    @ViewBuilder private func bluetoothChecks(_ report: DeviceReport) -> some View {
        if model.offersBluetoothChecks {
            card {
                VStack(alignment: .leading, spacing: 6) {
                    Text("检查 DPI 和灯光").font(.system(size: 13, weight: .semibold))
                    Text("Your mouse answered. MacBasilisk V3X can switch it to its next DPI stage and back. Then it turns the lights dark, then red, for three seconds each. Red is only tried if your lights are one plain colour, which MacBasilisk V3X can put back. Everything goes back afterwards.")
                        .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if let problem = model.bluetoothChecksProblem {
                        Text(problem)
                            .font(.system(size: 12)).foregroundStyle(Color.batteryMid)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if model.bluetoothChecksProblem == nil {
                        Button { model.startBluetoothChecks() } label: {
                            startLabel("运行检查").font(.system(size: 13, weight: .semibold))
                        }
                        .buttonStyle(RazerProminentButtonStyle()).controlSize(.large)
                    } else {
                        RerunButton("重试") { model.startBluetoothChecks() }
                    }
                }
            }
        } else if model.bluetoothChecksRan {
            card {
                VStack(alignment: .leading, spacing: 4) {
                    outcomeRow("DPI", report.dpi.outcome)
                    if let error = report.dpi.error {
                        Text(error).font(.system(size: 11)).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if let data = report.lighting.data, data.anyShown {
                if data.dimShown { reportQuestion("灯光是否短暂熄灭？", $model.dimmed) }
                if data.redShown {
                    reportQuestion(data.dimShown ? "随后是否变红？" : "灯光是否短暂变红？",
                                   $model.turnedRed)
                }
                if data.redSkipped == true {
                    reportNote("Red was skipped. Your lights run an effect MacBasilisk V3X can't put back over Bluetooth.")
                }
                reportNote(data.restored ? "已恢复所有设置。" : "部分设置未能恢复，请检查鼠标灯光。")
            } else {
                outcomeRow("灯光", report.lighting.outcome)
                if let error = report.lighting.error { reportNote(error) }
            }
            if model.offersBluetoothChecksAgain {
                HStack(spacing: 12) {
                    RerunButton("重新检查") { model.startBluetoothChecks() }
                    Text("Missed the lights? They can change once more.")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var dpiButton: some View {
        VStack(alignment: .leading, spacing: 10) {
            stepTitle("DPI 键", changes: true)
            if model.dpiButtonListening {
                card {
                    VStack(alignment: .leading, spacing: 10) {
                        pressRow("轻按一次 DPI 键。", done: model.dpiButtonPresses.taps > 0)
                        pressRow("按住两秒后松开。", done: model.dpiButtonPresses.holds > 0)
                        Text(Self.dpiButtonPrompt(model.dpiButtonPresses))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(model.dpiButtonPresses == .init() ? Color.secondary : Color.razerGreenText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                reportNote("The button won't change the DPI for now. If MacBasilisk V3X doesn't hear a press, press Done anyway. That's useful to know too.")
            } else if model.dpiButtonRunning {
                reportRunning("Switching your mouse's mode. Leave it on…")
            } else if let data = model.report?.dpiButton {
                card {
                    VStack(alignment: .leading, spacing: 8) {
                        reportRow("DPI 键", Self.dpiButtonSummary(data), color: data.presses.both ? .razerGreenText : .secondary)
                        Text(Self.dpiButtonResult(data))
                            .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        if model.offersDpiButtonCheck { RerunButton("重试") { model.startDpiButtonCheck() } }
                    }
                }
            } else {
                reportNote("This shows whether your mouse's DPI button could be remapped. MacBasilisk V3X asks the mouse to hand the button to your Mac, listens while you press it, then switches the mouse back.")
                card {
                    Text("This may not have been tried on your model, and it could drop the Bluetooth connection. If the DPI button stops working afterwards, switch the mouse off and on.")
                        .font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
                }
                reportNote("No DPI button on your mouse? Press Skip.")
            }
            if !model.dpiButtonRunning, let problem = model.dpiButtonProblem { reportWarning(problem) }
        }
    }

    private var sideKeypad: some View {
        VStack(alignment: .leading, spacing: 10) {
            stepTitle("侧键区", changes: true)
            switch model.sideKeypadPhase {
            case .seized, .listening:
                card {
                    VStack(alignment: .leading, spacing: 10) {
                        pressRow(model.sideKeypadPhase == .seized ? "Press side button 1 once." : "Press side button 1 once more.",
                                 done: model.sideKeypadHeard)
                        Text(model.sideKeypadHeard ? "Heard it. One moment…" : "正在监听…")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(model.sideKeypadHeard ? Color.razerGreenText : Color.secondary)
                    }
                }
                if model.sideKeypadMock != nil {
                    reportWarning("Pretend Naga: press 1 on your keyboard for side button 1.")
                }
                reportNote(model.sideKeypadPhase == .seized
                           ? "If a 1 gets typed somewhere, that's fine. It's part of what this finds out."
                           : "Button 1 types F16 to F19 for a moment. MacBasilisk V3X puts it back straight after.")
            case .writing:
                reportRunning("Changing side button 1 for a moment…")
            case .restoring:
                reportRunning("Putting side button 1 back…")
            case .idle:
                if let data = model.report?.sideKeypad {
                    card {
                        VStack(alignment: .leading, spacing: 8) {
                            reportRow("Holding the keypad", Self.sideKeypadSeizeSummary(data),
                                      color: data.seizedHeard == true && data.seizedReachedMac == false ? .razerGreenText : .secondary)
                            reportRow("Changing the button", Self.sideKeypadWriteSummary(data),
                                      color: data.standInHeard ? .razerGreenText : .secondary)
                            if let restored = data.restored {
                                reportRow("已恢复", restored ? "是" : "尚未恢复", color: restored ? .razerGreenText : .batteryMid)
                            }
                        }
                    }
                } else {
                    reportNote("This finds out how MacBasilisk V3X could remap your side keypad. It has two parts, and each asks you to press side button 1 once.")
                    card {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("1. MacBasilisk V3X tries to take the keypad for itself. Nothing on the mouse changes.")
                            Text("2. MacBasilisk V3X sets side button 1 to a spare key (F16 to F19) in the mouse's memory, listens while you press it, then puts it back and checks.")
                        }
                        .font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
                    }
                    reportNote("If MacBasilisk V3X quits before putting it back, it puts it back the next time it runs with this mouse plugged in. Rather not? Press Skip.")
                }
            }
            if model.sideKeypadPhase == .idle, let problem = model.sideKeypadProblem { reportWarning(problem) }
        }
    }

    nonisolated static func sideKeypadSeizeSummary(_ data: DeviceReport.SideKeypadData) -> String {
        guard data.seizedHeard != nil else { return data.seize.isEmpty ? "No keypad channel" : "macOS said no" }
        switch (data.seizedHeard == true, data.seizedReachedMac) {
        case (true, false): return "正常"
        case (true, true): return "Heard, but the key still got through"
        case (true, nil): return "已检测到"
        case (false, _): return "未检测到"
        }
    }

    nonisolated static func sideKeypadWriteSummary(_ data: DeviceReport.SideKeypadData) -> String {
        if data.entries.isEmpty { return "No button typing 1 found" }
        if !data.listened { return "The mouse didn't take it" }
        if data.standInHeard { return data.tapSaw.isEmpty ? "Works, macOS didn't see the key" : "正常" }
        return "No change heard"
    }

    private func pressRow(_ text: String, done: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(done ? Color.razerGreenText : .secondary)
                .accessibilityHidden(true)
            Text(text).font(.system(size: 13, weight: .semibold))
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(done ? "已检测到" : "尚未检测到")
    }

    /// The answer to each press while the DPI button check listens.
    nonisolated static func dpiButtonPrompt(_ presses: DeviceReport.DpiButtonPresses) -> String {
        switch (presses.taps, presses.holds) {
        case (0, 0): return "正在监听…"
        case (1, 0): return "Heard your tap. Now hold the button."
        case (_, 0): return "That came through as a tap. Keep the button down longer."
        case (0, _): return "Heard your hold. Now tap the button."
        default: return "Heard both. If your mouse has another DPI button, press that one too. Then press Done."
        }
    }

    nonisolated static func dpiButtonSummary(_ data: DeviceReport.DpiButtonData) -> String {
        guard data.listened else { return data.driverWrite == .unreadable ? "鼠标未响应" : "不支持此模式" }
        switch (data.presses.taps > 0, data.presses.holds > 0) {
        case (true, true): return "Tap and hold recorded"
        case (true, false): return "Tap recorded, no hold"
        case (false, true): return "Hold recorded, no tap"
        case (false, false): return "No press heard"
        }
    }

    nonisolated static func dpiButtonResult(_ data: DeviceReport.DpiButtonData) -> String {
        if data.driverWrite == .unreadable { return "Nothing was changed. Wake your mouse and try again, or press Next to go on." }
        if data.restored == false {
            return "MacBasilisk V3X couldn't confirm your mouse is back in its normal mode. Switch the mouse off and on to be sure."
        }
        if data.driver?.linkDropped == true { return "Your mouse went off Bluetooth in that mode. That's useful to know, and it's in the report." }
        guard data.listened else { return "Your mouse didn't switch modes. That's useful to know, and it's in the report." }
        let back = "Your mouse is back in its normal mode."
        switch (data.presses.taps > 0, data.presses.holds > 0) {
        case (true, true): return back
        case (true, false): return back + " To record both, try again: tap the button once, then keep it down for two full seconds."
        case (false, true): return back + " To record both, try again: tap the button briefly, then hold it."
        case (false, false): return back + " You can try again. If it stays silent, that's useful to know too."
        }
    }

    private var permission: some View {
        VStack(alignment: .leading, spacing: 12) {
            reportTitle("请先授权")
            reportNote("读取电量、DPI 和灯光需要输入监控权限。未授权时只能运行第一步。")
            card {
                VStack(alignment: .leading, spacing: 6) {
                    Text("输入监控").font(.system(size: 13, weight: .semibold))
                    if model.needsRelaunch {
                        Text("权限已授予，重启应用后生效。重启后将自动重新打开测试。")
                            .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text("请在弹窗中授权。如果之前拒绝过，请前往系统设置。")
                            .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if !model.needsRelaunch {
                Button("打开系统设置") { model.openSettings() }.buttonStyle(.link)
            }
        }
    }

    private var identify: some View {
        VStack(alignment: .leading, spacing: 10) {
            stepTitle("识别设备", changes: false)
            reportNote("macOS 提供的设备信息")
            if model.running {
                reportRunning("正在查询鼠标…")
            } else if let report = model.report {
                card {
                    VStack(spacing: 4) {
                        reportRow("名称", report.device.name)
                        reportRow("产品编号", String(format: "0x%04X", report.device.productID))
                        reportRow("固件", report.identify.data?.firmware ?? "未知")
                        reportRow("接口", "\(report.device.interfaces.count)" + (report.device.controlInterface != nil ? "，已找到控制接口" : ""))
                        reportRow("命令格式", commandFormat(report.identify.data))
                    }
                }
                outcomeRow("识别设备", report.identify.outcome)
                VStack(alignment: .leading, spacing: 4) {
                    Text("如何连接鼠标？").font(.system(size: 12))
                    ChoiceButtons(selection: $model.connection, options: [
                        .init(value: .some(.cable), title: "有线", icon: "cable.connector"),
                        .init(value: .some(.dongle), title: "接收器", icon: "antenna.radiowaves.left.and.right"),
                        .init(value: nil, title: "不确定", icon: "questionmark.circle"),
                    ])
                }
            }
        }
    }

    private func commandFormat(_ data: DeviceReport.IdentifyData?) -> String {
        guard let data, let id = data.standardId else { return "No format answered" }
        let answered = data.standardAttempts.filter(\.answered).map { String(format: "0x%02X", $0.id) }
        return String(format: "0x%02X", id) + (answered.count > 1 ? " (also \(answered.dropFirst().joined(separator: ", ")))" : "")
    }

    private var battery: some View {
        VStack(alignment: .leading, spacing: 10) {
            if model.notOnMouse(.battery) != nil {
                reportTitle("电量")
                notOnMouse("电量")
            } else {
                stepTitle("电量", changes: false)
                reportNote("读取电量和充电状态。")
                batteryBody
            }
        }
    }

    @ViewBuilder private var batteryBody: some View {
        if model.running {
            reportRunning("正在读取电量…")
        } else if let record = model.report?.battery {
            card {
                VStack(spacing: 4) {
                    reportRow("电量", record.data?.percent.map { "\($0)%" } ?? "无响应")
                    reportRow("充电中", record.data?.charging.map { $0 ? "是" : "否" } ?? "无响应")
                }
            }
            outcomeRow("电量", record.outcome)
            reportNote("Plug in the cable now and check again to see charging detected.")
            RerunButton("重新检查") { Task { await model.runBattery() } }
        }
    }

    private var dpi: some View {
        VStack(alignment: .leading, spacing: 10) {
            stepTitle("DPI", changes: true)
            reportNote("临时调整约 50 DPI，读取结果后恢复原值。")
            if model.running {
                reportRunning("正在测试 DPI…")
            } else if let record = model.report?.dpi, record.data != nil || record.error != nil {
                card {
                    VStack(spacing: 4) {
                        reportRow("原始值", record.data?.original.map(String.init) ?? "无响应")
                        reportRow("测试值和回读值", "\(record.data?.test.map(String.init) ?? "–"), \(record.data?.readBack.map(String.init) ?? "–")")
                        reportRow("已恢复", record.data?.restored == true ? "是" : "否", color: record.data?.restored == true ? .razerGreenText : .batteryMid)
                        if let stages = record.data?.stages { reportRow("档位", stages.map(String.init).joined(separator: " · ")) }
                        if let max = record.data?.maxProbe { reportRow("保留的最高值", String(max)) }
                    }
                }
                outcomeRow("DPI", record.outcome)
            } else {
                Toggle(isOn: $model.maxProbe) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Also find the highest DPI").font(.system(size: 12))
                        Text("Asks for the maximum and records what the mouse keeps. Your pointer may jump for a moment.")
                            .font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .toggleStyle(.checkbox)
            }
        }
    }

    private var polling: some View {
        VStack(alignment: .leading, spacing: 10) {
            stepTitle("回报率", changes: true)
            reportNote(model.testsFasterPolling
                       ? "测试另一个回报率和一个超过 1000 Hz 的回报率，逐个读取后恢复原值。"
                       : "测试另一个回报率，读取后恢复原值。")
            if model.running {
                reportRunning("正在测试回报率…")
            } else if let record = model.report?.polling, record.data != nil || record.error != nil {
                card {
                    VStack(spacing: 4) {
                        reportRow("原始值", record.data?.original.map { "\($0) Hz" } ?? "无响应")
                        reportRow("测试值和回读值", "\(record.data?.test.map { "\($0) Hz" } ?? "–"), \(record.data?.readBack.map { "\($0) Hz" } ?? "–")")
                        reportRow("已恢复", record.data?.restored == true ? "是" : "否", color: record.data?.restored == true ? .razerGreenText : .batteryMid)
                    }
                }
                outcomeRow("回报率", record.outcome)
            }
        }
    }

    private var lighting: some View {
        VStack(alignment: .leading, spacing: 10) {
            if model.notOnMouse(.lighting) != nil {
                reportTitle("灯光")
                notOnMouse("灯光")
            } else {
                stepTitle("灯光", changes: true)
                lightingBody
            }
        }
    }

    @ViewBuilder private var lightingBody: some View {
        if model.running {
            reportRunning(model.colourOnlyLighting ? "请观察鼠标，灯光将短暂变红…"
                          : model.fixedColorLighting ? "请观察鼠标，灯光将短暂熄灭…" : "请观察鼠标，灯光将先熄灭再变红…")
        } else if let record = model.report?.lighting, record.data != nil {
            if let data = record.data, data.anyShown {
                if data.dimShown { reportQuestion("灯光是否短暂熄灭？", $model.dimmed) }
                if data.redShown {
                    reportQuestion(data.dimShown ? "随后是否变红？" : "灯光是否短暂变红？",
                                   $model.turnedRed)
                }
                reportNote(data.restored ? "已恢复所有设置。" : "部分设置未能恢复，请在主面板检查灯光。")
            } else {
                outcomeRow("灯光", record.outcome)
            }
        } else {
            reportNote(model.colourOnlyLighting
                       ? "Watch your mouse while this runs. Its lights turn red for three seconds, then go back to MacBasilisk V3X's current lighting setting."
                       : model.fixedColorLighting
                       ? "Watch your mouse while this runs. Its lights go dark for three seconds, then come back to your brightness. If they are off, they come on first. This mouse has one fixed colour, so there is no colour check."
                       : "Watch your mouse while this runs. Its lights go dark for three seconds, then turn red for three seconds. If they are off, they come on first. Afterwards they go back to your brightness and to MacBasilisk V3X's current lighting setting.")
        }
    }

    private var buttons: some View {
        VStack(alignment: .leading, spacing: 10) {
            stepTitle("侧键", changes: false)
            reportNote(model.recordKeys
                ? "请逐个按下额外按键各一次。此时请只按鼠标按键。"
                : "请逐个按下额外按键各一次。仅监听这只鼠标。")
            if let warning = Self.softwareWarning(model.software) { reportWarning(warning) }
            if model.listening || model.recordKeys {
                card {
                    VStack(alignment: .leading, spacing: 6) {
                        let nothing = model.buttonsSeen.isEmpty && model.keysSeen.isEmpty
                        Text(nothing ? "暂无" : "已检测")
                            .font(.system(size: 11)).foregroundStyle(.secondary)
                        FlowLayout(spacing: 6) {
                            ForEach(model.buttonChips, id: \.self) { label in
                                chip(ButtonCapture.friendlyName(label), color: .razerGreen)
                            }
                            ForEach(model.keysSeen, id: \.self) { key in
                                chip(key.displayName + (key.postedBy.map { " (from \($0))" } ?? ""), color: .batteryMid)
                            }
                        }
                    }
                }
            }
            if model.listening {
                reportNote("Side keys that type numbers are normal on some models. That's useful to know too.")
            } else {
                reportWarning("MacBasilisk V3X can't hear this mouse's buttons right now. Recording keys below may still catch them.")
            }
            unheardQuestion
            Toggle(isOn: $model.recordKeys) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Also record keyboard keys").font(.system(size: 12))
                    Text("For side buttons set to type a shortcut, like Ctrl+C. This also hears your keyboard. So while it's on, press only the mouse's buttons. MacBasilisk V3X keeps just each key and its modifiers, and only while this step is open. Turning it off clears them.")
                        .font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            .toggleStyle(.checkbox)
            if let problem = model.keyCaptureProblem {
                reportWarning(problem)
                Button("打开系统设置") { model.openSettings() }.buttonStyle(.link)
            }
        }
    }

    /// "Did every button you pressed show up?" (`ButtonsData.unheard`). Some buttons change
    /// the DPI or profile inside the mouse and send the Mac nothing, so only the person knows
    /// they pressed one.
    private var unheardQuestion: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Did every button you pressed show up here?").font(.system(size: 12))
            ChoiceButtons(selection: Binding<Int?>(
                get: { model.unheard.map { min($0, 1) } },
                set: { model.unheard = $0 == 0 ? 0 : max(model.unheard ?? 1, 1) }
            ), options: [
                .init(value: .some(0), title: "是", icon: "checkmark.circle"),
                .init(value: .some(1), title: "Some didn't", icon: "exclamationmark.circle"),
            ])
            if let count = model.unheard, count > 0 {
                Stepper(value: Binding(get: { count }, set: { model.unheard = $0 }), in: 1...24) {
                    Text("\(count) didn't show up").font(.system(size: 12))
                }
                reportNote("Some buttons change the DPI or profile inside the mouse and never tell the Mac. Knowing they're there helps us make them remappable.")
            }
        }
    }

    private func chip(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .padding(.horizontal, 9).padding(.vertical, 4)
            .background(Capsule().fill(color.opacity(0.25)))
    }

    /// What the button step and Review say about software that can take the buttons, or nil
    /// when there is none.
    nonisolated static func softwareWarning(_ software: DeviceReport.SoftwareData) -> String? {
        let names = DeviceTestVerdict.names
        var lines: [String] = []
        if !software.razer.isEmpty {
            lines.append("Razer software is running: \(names(software.razer)). It can take over the side buttons, so MacBasilisk V3X may not see them. Quit it and press the buttons again.")
        }
        if !software.mouseTaps.isEmpty {
            lines.append("\(names(software.mouseTaps)) also \(software.mouseTaps.count == 1 ? "watches" : "watch") mouse buttons and can catch them before MacBasilisk V3X does.")
        }
        return lines.isEmpty ? nil : lines.joined(separator: " ")
    }

    @ViewBuilder private var review: some View {
        if model.sendState == .sent, let report = model.finalReport(), let verdict = report.verdict {
            sent(report, verdict)
        } else {
            reviewForm
        }
    }

    private func sent(_ report: DeviceReport, _ verdict: DeviceTestVerdict) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            reportTitle("感谢反馈")
            card {
                Text(model.focus == nil ? verdict.thankYou(firmware: report.identify.data?.firmware)
                     : DeviceTestVerdict.focusedThankYou(verdict, leftOut: model.leftOut(verdict)))
                    .font(.system(size: 13)).fixedSize(horizontal: false, vertical: true)
            }
            reportNote(report.replyEmail.map { "Your report is on its way to the maintainer, who can reply to \($0)." }
                 ?? "Your report is on its way to the maintainer.")
            // Only once the report is sent: the person has just helped, and the ask is the
            // footer's quiet button, not a banner. Before the test-again cards' next steps.
            reportNote(Self.tipLine(model.support))
            if report.device.connection == .bluetooth {
                card {
                    Text("Over its dongle or cable, MacBasilisk V3X can run the full test. If your mouse has either, switch to it and run the test again from the menu.")
                        .font(.system(size: 13)).fixedSize(horizontal: false, vertical: true)
                }
            }
            if let other = model.otherLink {
                card {
                    Text(other == .cable
                         ? "On its cable, this mouse is a different product to MacBasilisk V3X, so it needs its own test. If you can, plug the cable in, unplug the dongle, and press Test again."
                         : "On its dongle, this mouse is a different product to MacBasilisk V3X, so it needs its own test. If you can, unplug the cable, switch the mouse to its dongle, and press Test again.")
                        .font(.system(size: 13)).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var reviewForm: some View {
        let report = model.finalReport()
        return VStack(alignment: .leading, spacing: 10) {
            reportTitle("查看报告")
            reportNote(model.canSend
                ? "点击“发送”会通过邮件将报告发给维护者。也可以复制报告或粘贴至 GitHub 问题。选择前不会发送任何内容。"
                : "可复制报告或将其粘贴到 GitHub 问题中。选择前不会发送任何内容。")
            if let report, let verdict = report.verdict {
                card {
                    VStack(spacing: 4) {
                        reportRow(report.device.name, String(format: "0x%04X", report.device.productID) + (report.identify.data?.firmware.map { ", \($0)" } ?? ""))
                        if !verdict.passed.isEmpty { reportRow("有效", verdict.passed.joined(separator: ", "), color: .razerGreenText) }
                        if !verdict.failed.isEmpty { reportRow("无效", verdict.failed.joined(separator: ", "), color: .batteryMid) }
                        if !verdict.notSupported.isEmpty { reportRow("此鼠标无此功能", verdict.notSupported.joined(separator: ", ")) }
                        let leftOut = model.leftOut(verdict)
                        if !leftOut.isEmpty { reportRow("已验证", leftOut.joined(separator: ", ")) }
                        let skipped = verdict.skipped.filter { !leftOut.contains($0) }
                        if !skipped.isEmpty { reportRow("已跳过", skipped.joined(separator: ", ")) }
                        if let unheard = report.buttons.data?.unheard, unheard > 0 {
                            reportRow("未检测到的按键", "\(unheard)")
                        }
                        if let data = report.dpiButton {
                            reportRow("DPI 键", Self.dpiButtonSummary(data))
                        }
                        if let keys = report.buttons.data?.keys {
                            reportRow(report.buttons.outcome == .passed || keys.isEmpty ? "已记录按键" : "Keys only, no buttons",
                                      keys.isEmpty ? "无" : keys.map(\.displayName).joined(separator: ", "))
                        }
                    }
                }
                if let warning = report.software.flatMap(Self.softwareWarning) { reportWarning(warning) }
                reportNote("The report also names any Razer apps or apps that watch mouse buttons running on this Mac. With keys recorded, it names any app that sent one. Nothing else about your apps. A GitHub issue names only Razer's.")
                ClickableDisclosure("显示完整报告") {
                    ScrollView {
                        Text(DeviceReportOutput.json(report, forPublic: true))
                            .font(.system(size: 10, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(height: 110)
                }
                .font(.system(size: 11))
            }
            if model.testsDock {
                // The report names only the dock: the mouse on it answers under the dock's ID.
                TextField("Which mouse is on the dock? (optional)", text: Binding(
                    get: { model.dockMouse },
                    set: { model.dockMouse = String($0.prefix(DeviceTestModel.maxDockMouse)) }))
                    .inputBox()
            }
            TextField("姓名或 GitHub 用户名（可选）", text: $model.credit)
                .inputBox()
            // Only Send carries it, so without the Worker there's nowhere for it to go.
            if model.canSend {
            VStack(alignment: .leading, spacing: 6) {
                TextField("如需回复，请填写邮箱（可选）", text: $model.replyEmail)
                    .inputBox()
                if let problem = model.emailProblem {
                    reportWarning(problem)
                } else {
                    // Copy and the GitHub issue are public-facing, so they leave it out.
                    Text("仅点击“发送”时附上姓名和邮箱，仅维护者可见。")
                        .font(.system(size: 10)).foregroundStyle(.secondary)
                }
            }
            }
            VStack(alignment: .trailing, spacing: 2) {
                TextEditor(text: Binding(get: { model.comment },
                                         set: { model.comment = String($0.prefix(model.commentLimit)) }))
                    .editorBox(placeholder: "意见或反馈（可选）", isEmpty: model.comment.isEmpty)
                // Verbatim: a localized number would print 2000 as "2.000" in some regions.
                Text(verbatim: "\(model.comment.count) / \(model.commentLimit)")
                    .font(.system(size: 10))
                    .foregroundStyle(model.comment.count > model.commentLimit ? Color.batteryMid : .secondary)
                // The dock field grew after the comment was written: say what gets cut.
                if model.comment.count > model.commentLimit {
                    Text("The end of your comment won't fit with the dock's mouse and will be cut.")
                        .font(.system(size: 10)).foregroundStyle(Color.batteryMid)
                }
            }
            if model.copied { reportNote("已复制。") }
            if model.issueOpened { reportNote("The full report is on your clipboard. Paste it into the issue before you submit it.") }
            switch model.sendState {
            case .sending: reportRunning("正在发送…")
            case .failed(let outcome):
                reportSendFailure(Self.sendFailure(outcome), mail: ProjectLinks.mail(
                    subject: "MacRazer device report" + (report.map { ": \($0.device.name)" } ?? "")))
            case .idle, .sent: EmptyView()
            }
        }
    }

    /// The thank-you screen's line for the tip button. A mouse MacRazer can't control yet
    /// isn't saving anyone a trip to Windows, so its line says what a tip does instead.
    static func tipLine(_ support: RazerDevices.LinkSupport) -> String {
        support == .unknown
            ? "MacBasilisk V3X is free and built in spare time. Tips help it learn more mice like yours."
            : "MacBasilisk V3X is free. If it saves you a trip to Windows, a tip keeps it going."
    }

    /// What the report windows say when Send fails, ending with how to reach us by email
    /// instead. `emailHint` is that ending, as each window puts it.
    /// `offersGitHub` is whether the window has an Open GitHub issue button to point to.
    static func sendFailure(_ outcome: DeviceReportSender.Outcome,
                            emailHint: String = "press Copy and review the report before posting to \(ProjectLinks.contactEmail)",
                            offersGitHub: Bool = true) -> String {
        switch outcome {
        case .tooMany:
            return "Your report wasn't sent: there have been too many from here today. Try again tomorrow, or \(emailHint)."
        case .refused where offersGitHub:
            return "Your report wasn't sent: the report server didn't accept it. Open a GitHub issue, or \(emailHint)."
        case .refused:
            return "Your report wasn't sent: the report server didn't accept it. You can still \(emailHint)."
        case .unavailable, .sent:
            return "Your report wasn't sent: the report server couldn't be reached. Check your internet connection and try again, or \(emailHint)."
        }
    }

    // MARK: Footer

    /// Large buttons, unless a screen's row doesn't fit at that size. The longest row is the
    /// start screen of a partly supported mouse that also offers the Bluetooth test.
    private var footer: some View {
        ViewThatFits(in: .horizontal) {
            footerRow.controlSize(.large)
            footerRow.controlSize(.regular)
        }
    }

    @ViewBuilder private var footerRow: some View {
        HStack {
            switch model.stage {
            case .intro where model.support == .full && model.checkup:
                Button("取消", action: onClose)
                Spacer()
                Button { model.start() } label: { startLabel("开始") }.keyboardShortcut(.defaultAction).buttonStyle(RazerProminentButtonStyle())
                    .disabled(model.running)
            case .intro where model.support == .full:
                Button("仍然测试") { model.start() }.disabled(model.running)
                Spacer()
                // A verified mouse on Bluetooth: "仍然测试" can only say to switch links, so
                // the Bluetooth test is offered here too.
                if model.offersBluetoothTest {
                    Button("蓝牙测试") { model.startBluetooth() }.disabled(model.running)
                }
                Button("关闭", action: onClose).keyboardShortcut(.defaultAction).buttonStyle(RazerProminentButtonStyle())
            case .intro where model.bluetoothTestFirst:
                // The mouse is on Bluetooth: the USB test would only stop and say so.
                Button("取消", action: onClose)
                Spacer()
                Button("蓝牙测试") { model.startBluetooth() }.keyboardShortcut(.defaultAction)
                    .buttonStyle(RazerProminentButtonStyle()).disabled(model.running)
            case .intro:
                Button("取消", action: onClose)
                Spacer()
                if model.offersBluetoothTest {
                    Button("蓝牙测试") { model.startBluetooth() }.disabled(model.running)
                }
                if case .partly = model.support {
                    Button("完整测试") { model.start() }.disabled(model.running)
                    Button("仅测试未验证项目") { model.start(missingOnly: true) }
                        .keyboardShortcut(.defaultAction).buttonStyle(RazerProminentButtonStyle())
                        .disabled(model.running)
                } else {
                    Button { model.start() } label: { startLabel("开始") }.keyboardShortcut(.defaultAction).buttonStyle(RazerProminentButtonStyle())
                        .disabled(model.running)
                }
            case .permission:
                Button("跳过并继续") { model.continueWithoutAccess() }
                Spacer()
                if model.needsRelaunch {
                    Button("退出并重新打开") { model.relaunchAndResume() }.keyboardShortcut(.defaultAction).buttonStyle(RazerProminentButtonStyle())
                } else {
                    Button("授权") { model.grantAccess() }.keyboardShortcut(.defaultAction).buttonStyle(RazerProminentButtonStyle())
                }
            case .bluetooth:
                Spacer()
                Button { model.next() } label: { nextLabel("下一步") }.disabled(model.running || !model.lightingAnswered)
                    .keyboardShortcut(.defaultAction).buttonStyle(RazerProminentButtonStyle())
            case .review where model.sendState == .sent:
                // The next step the screen asks for comes first.
                if model.otherLink != nil { RerunButton("重新测试", compact: true) { model.testAgain() } }
                Link(destination: ProjectLinks.tip) {
                    Label {
                        Text("赞赏原作者 SorcRR")
                    } icon: {
                        // Multicolor: a bordered button tints a plain symbol with its label color.
                        Image(systemName: "heart.fill").symbolRenderingMode(.multicolor)
                            .foregroundStyle(Color(nsColor: .systemRed))
                    }
                }
                .buttonStyle(.bordered)
                .help("在浏览器中打开 Ko-fi 页面")
                Spacer()
                Button("完成", action: onClose).keyboardShortcut(.defaultAction).buttonStyle(RazerProminentButtonStyle())
            case .review:
                Button("复制") { model.copyReport() }
                Button("在 GitHub 提交问题") { model.openGitHubIssue() }
                Spacer()
                Button("完成", action: onClose)
                // Green as the screen's main action, but no default shortcut: Return in the email
                // or credit field would send the report before the comment is written, and it
                // can't be sent twice.
                if model.canSend {
                    Button("发送") { model.send() }
                        .buttonStyle(RazerProminentButtonStyle())
                        .disabled(model.sendState == .sending || model.emailProblem != nil)
                }
            default:
                Button("返回") { model.back() }.disabled(model.running || model.stage == .identify)
                Spacer()
                if let index = model.visibleSteps.firstIndex(of: model.stage) {
                    Text("第 \(index + 1) 步，共 \(model.visibleSteps.count - 1) 步")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer()
                stepButtons
            }
        }
    }

    /// Run and Skip for steps that change something and haven't run yet; Next otherwise.
    @ViewBuilder private var stepButtons: some View {
        switch model.stage {
        case .dpi where model.report?.dpi.data == nil && model.report?.dpi.error == nil:
            Button("跳过") { skip() }.disabled(model.running)
            Button { runCurrentStep() } label: { startLabel("运行") }.disabled(model.running).keyboardShortcut(.defaultAction).buttonStyle(RazerProminentButtonStyle())
        case .polling where model.report?.polling.data == nil && model.report?.polling.error == nil:
            Button("跳过") { skip() }.disabled(model.running)
            Button { runCurrentStep() } label: { startLabel("运行") }.disabled(model.running).keyboardShortcut(.defaultAction).buttonStyle(RazerProminentButtonStyle())
        case .lighting where model.report?.lighting.data == nil && model.notOnMouse(.lighting) == nil:
            Button("跳过") { skip() }.disabled(model.running)
            Button { runCurrentStep() } label: { startLabel("运行") }.disabled(model.running).keyboardShortcut(.defaultAction).buttonStyle(RazerProminentButtonStyle())
        case .dpiButton where model.dpiButtonRunning:
            // No Return shortcut: what the DPI button sends could be one. Green once there's
            // nothing left to press.
            if model.dpiButtonPresses.both {
                Button("完成") { model.finishDpiButtonListening() }.buttonStyle(RazerProminentButtonStyle())
                    .disabled(!model.dpiButtonListening)
            } else {
                Button("完成") { model.finishDpiButtonListening() }.disabled(!model.dpiButtonListening)
            }
        case .dpiButton where model.report?.dpiButton == nil:
            Button("跳过") { model.next() }.disabled(model.running)
            Button { model.startDpiButtonCheck() } label: { startLabel("开始") }.disabled(!model.offersDpiButtonCheck)
                .keyboardShortcut(.defaultAction).buttonStyle(RazerProminentButtonStyle())
        case .sideKeypad where model.sideKeypadPhase == .seized || model.sideKeypadPhase == .listening:
            // No Return shortcut: the side buttons type keys.
            Button("完成") { model.finishSideKeypadListening() }
        case .sideKeypad where model.report?.sideKeypad == nil:
            Button("跳过") { model.next() }.disabled(model.running)
            Button { model.startSideKeypadCheck() } label: { startLabel("开始") }.disabled(!model.offersSideKeypadCheck)
                .buttonStyle(RazerProminentButtonStyle())
        case .buttons:
            // No Return shortcut while keys are recorded: the Return that pressed Next would
            // land in the report as a key, and a side button set to Return would skip ahead.
            Button { model.next() } label: { nextLabel(model.buttonsSeen.isEmpty && model.keysSeen.isEmpty ? "跳过" : "下一步") }
                .keyboardShortcut(model.recordKeys ? nil : .defaultAction).buttonStyle(RazerProminentButtonStyle())
        default:
            Button { model.next() } label: { nextLabel("下一步") }
                .disabled(model.running || model.report == nil || (model.stage == .lighting && !model.lightingAnswered))
                .keyboardShortcut(.defaultAction).buttonStyle(RazerProminentButtonStyle())
        }
    }

    // MARK: Pieces

    /// A green footer button that starts something: a play icon before the title.
    private func startLabel(_ title: String) -> some View {
        Label(title, systemImage: "play.fill")
    }

    /// A green footer button that moves on: the title, then a chevron.
    private func nextLabel(_ title: String) -> some View {
        HStack(spacing: 5) {
            Text(title)
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).accessibilityHidden(true)
        }
    }

    /// A step for something the mouse doesn't have: it says so, and Next moves on.
    private func notOnMouse(_ what: String) -> some View {
        reportNote("Your \(model.deviceName) has no \(what), so there's nothing to test here. Click Next to go on.")
    }

    private func stepTitle(_ text: String, changes: Bool) -> some View {
        HStack(spacing: 8) {
            reportTitle(text)
            tag(changes ? "临时修改后恢复" : "仅读取", color: changes ? .batteryMid : .razerGreenText)
        }
    }

    private func tag(_ text: String, color: Color) -> some View {
        Text(text).font(.system(size: 10, weight: .medium)).foregroundStyle(color)
            .padding(.horizontal, 8).padding(.vertical, 2)
            .background(Capsule().fill(color.opacity(0.18)))
    }

    private func outcomeRow(_ label: String, _ outcome: DeviceReport.Outcome) -> some View {
        let (text, color): (String, Color) = {
            switch outcome {
            case .passed: return ("正常", .razerGreenText)
            case .failed: return ("无效", .batteryMid)
            case .notSupported: return ("此鼠标无此功能", .secondary)
            case .skipped: return ("已跳过", .secondary)
            }
        }()
        return reportRow(label, text, color: color)
    }

}
