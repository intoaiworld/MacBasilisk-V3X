// SPDX-License-Identifier: GPL-2.0-or-later
// Modified for MacBasilisk V3X by liuru96 on 2026-12-22.
// Part of MacRazer, a control app for Razer mice on macOS. See LICENSE and NOTICE.md.

import SwiftUI

enum DPIShortcutModifiers {
    static func hidValue(from flags: CGEventFlags) -> UInt8 {
        var value: UInt8 = 0
        if flags.contains(.maskControl) { value |= 0x01 }
        if flags.contains(.maskShift) { value |= 0x02 }
        if flags.contains(.maskAlternate) { value |= 0x04 }
        if flags.contains(.maskCommand) { value |= 0x08 }
        return value
    }
}

struct RemapView: View {
    @ObservedObject var remapper: ButtonRemapper
    var controller: MouseController?
    var onBack: (() -> Void)?
    /// The popover's sub-page width; the window's is 440.
    var width: CGFloat = 440
    /// The two-column popover: the buttons on the left, the DPI button and notes on the right.
    var twoColumns = false
    /// For the `render-remap gesture` preview: the button whose gesture editor is open.
    var previewGestureEditor: Int?
    /// For the `render-remap tip` preview: the tip note showing.
    var previewTipNote = false
    @State private var recordingButton: Int?
    @State private var recordingDpiCycleShortcut = false
    @State private var recorderError: String?
    /// The button whose gesture editor is open.
    @State private var editingGesture: Int?
    /// The slot of `editingGesture` a custom shortcut is being recorded for.
    @State private var recordingSlot: GestureSlot?
    /// The open gesture editor's height, so the page is never shorter than it (`body`).
    @State private var gestureEditorHeight: CGFloat = 0
    /// The one tip note (`RemapTip`), kept up for as long as this page is open once it shows.
    @State private var showsTipNote = false

    @State private var selectedKey = 4
    private var usesMap: Bool { controller?.isBasiliskX == true && onBack == nil }

    @ViewBuilder private var mappedEditor: some View {
        HStack(alignment:.top,spacing:20) {
            BasiliskMap(selection:$selectedKey)
            ScrollView {
                VStack(alignment:.leading,spacing:14) {
                    if selectedKey < 6 { notices }
                    switch selectedKey {
                    case 2,3,4:
                        Text(selectedKey == 2 ? "滚轮按下" : selectedKey == 3 ? "侧键 4" : "侧键 5").font(.title2.bold())
                        buttonRow(selectedKey).background(Color.primary.opacity(0.05),in:RoundedRectangle(cornerRadius:16))
                        Text(selectedKey == 3 && remapper.mappings[3] == .screenRecording ? "单击开始或停止录制主屏幕，视频无声，存入「影片」。长按 0.6 秒后松开，打开系统录屏工具栏。工具栏选项仅用于从那里发起的录制。" : "选择功能后自动保存。选择方向手势，可分别设置单击、上滑、下滑、左滑和右滑。").font(.callout).foregroundStyle(.secondary)
                        Button("恢复默认") { remapper.setAction(.passthrough, for:selectedKey) }.buttonStyle(.plain).padding(10).modifier(GlassControl())
                        footer
                    case -1:
                        if controller?.deviceIsBluetooth == true { dpiAndModelNotes }
                        else { Text("DPI 键").font(.title2.bold()); Text("接收器模式下由鼠标循环切换档位。请切换到蓝牙后配置此键。") }
                    case 5:
                        Text("多功能扳机").font(.title2.bold())
                        Text("按住此键使用鼠标内置的第二套功能（HyperShift）。当前无法单独改写此键。")
                    case 6:
                        Text("5 号电池").font(.title2.bold())
                        Text("按仓内正负极标记装入一节 AA 电池。本机型不支持鼠标内充电。")
                    case 7:
                        Text("无线接收器").font(.title2.bold())
                        Text("从收纳槽取出接收器并插入电脑，将鼠标底部开关拨到 2.4 GHz。")
                    default:
                        Text(selectedKey == 0 ? "鼠标左键" : "鼠标右键").font(.title2.bold())
                        Text("保留系统点击功能，此键暂不支持自定义。")
                    }
                }.padding(5).frame(maxWidth:.infinity,alignment:.leading)
            }.frame(height:415)
        }
    }

    private var buttons: [Int] {
        Array(remapper.seenButtons.union(remapper.suggestedButtons).union(remapper.mappings.keys)).sorted()
    }

    private var isRecording: Bool { recordingButton != nil || recordingDpiCycleShortcut || recordingSlot != nil }

    /// The gesture editor's button, while it is still a gesture (applying a profile can
    /// change that with the editor open).
    private var gestureEditorButton: Int? {
        editingGesture.flatMap { remapper.gestureBindings(for: $0) != nil ? $0 : nil }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            if usesMap { mappedEditor } else if twoColumns {
                // What to do and how remapping works on the left; the mappings on the right.
                HStack(alignment: .top, spacing: 18) {
                    VStack(alignment: .leading, spacing: 14) {
                        notices
                        footer
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    VStack(alignment: .leading, spacing: 14) {
                        buttonList
                        dpiAndModelNotes
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                notices
                buttonList
                dpiAndModelNotes
                footer
            }
        }
        .padding(18)
        .frame(width: usesMap ? 814 : width)
        // Room for the gesture editor when the page has only a button or two, and at least its
        // own height with a margin: the DPI button's, with six rows and its checkbox, is taller
        // than the two-column popover's page, which would clip its top and bottom. The editor's
        // height doesn't depend on the page's, so this settles at once.
        .frame(minHeight: gestureEditorButton == nil ? nil : max(400, gestureEditorHeight + 24), alignment: .top)
        .onAppear {
            remapper.refreshAccessibility(prompt: false)
            showTipNoteIfDue()
            if let previewGestureEditor { editingGesture = previewGestureEditor }
            if previewTipNote { showsTipNote = true }
        }
        .overlay { if let button = gestureEditorButton { gestureEditor(button) } }
        // A mapping fired with the page open, the usual way someone tries a new one out.
        .onChangeCompat(of: remapper.tipNoteDue) { _, _ in showTipNoteIfDue() }
        // A button that stopped being a gesture under the open editor closes it for good, so
        // it can't pop up again if the button becomes one later.
        .onChangeCompat(of: gestureEditorButton) { _, now in
            if now == nil {
                editingGesture = nil
                recordingSlot = nil
            }
        }
        // After the gesture editor, so recording one of its slots shows on top of it.
        .overlay { if isRecording { recorderOverlay } }
        .background { if let controller { SideButtonCheckTrigger(controller: controller) } }
    }

    /// The permission banner, or the paused note and the "press a button" hint.
    @ViewBuilder private var notices: some View {
        if showsTipNote { tipNote }
        if let controller { SideButtonResetNotice(controller: controller) }
        if !remapper.remappingPermissionsGranted {
            accessibilityBanner
        } else {
            if remapper.remappingPaused { pausedNote }
            if remapper.showsCompetingApps { competingAppsNote }
            detectionHint
        }
    }

    private func showTipNoteIfDue() {
        guard remapper.tipNoteDue else { return }
        showsTipNote = true
        remapper.markTipNoteShown()
    }

    /// Once, after the first mapping that works: the moment a tip ask fits here.
    private var tipNote: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.razerGreenText)
            VStack(alignment: .leading, spacing: 6) {
                Text("按键已生效。MacBasilisk V3X 免费提供，欢迎赞赏支持开发。")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Link(destination: ProjectLinks.tip) {
                    Label("赞赏原作者 SorcRR", systemImage: "heart")
                }
                .font(.system(size: 11))
                .buttonStyle(.bordered)
                .controlSize(.small)
                .tint(.razerGreenText)
                .help("在浏览器中打开 Ko-fi 页面")
            }
            Spacer(minLength: 0)
            Button {
                showsTipNote = false
            } label: {
                Image(systemName: "xmark").font(.system(size: 9, weight: .semibold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.tertiary)
            .help("隐藏")
            .accessibilityLabel("隐藏")
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.razerGreenText.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }

    /// Another app can take a button's clicks before MacRazer sees them, and then the button
    /// never shows up here. Naming the app saves a support email.
    private var competingAppsNote: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle").foregroundStyle(Color.batteryMid)
            Text("按下侧键后若无反应，请退出 \(remapper.competingTapApps.joined(separator: "、")) 后重试。")
                .font(.system(size: 11)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.batteryMid.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
    }

    nonisolated static func competingAppsText(_ apps: [String]) -> String {
        let list = ListFormatter.english(apps)
        let pronoun = apps.count == 1 ? "it" : "them"
        return "If a side button doesn't show up here when you press it, \(list) may be taking "
            + "its clicks. Quit \(pronoun) and try again."
    }

    /// Why a Naga's side keypad doesn't show up here (`RazerDevices.hasSideKeypad`).
    nonisolated static func sideKeypadExplanation() -> String {
        "The numbered side buttons type number keys (1, 2, 3 and on), not mouse "
            + "buttons. macOS can't tell those keys from your keyboard's, so MacRazer can't "
            + "remap them yet."
    }

    /// How the gesture editor says a gesture is made. A mouse button's is held while the mouse
    /// moves. The DPI button of a mouse with private keys (`ButtonRemapper.supportsDpiPrivateKeys`)
    /// starts its gesture only once the firmware has recognised a long press, about a second in,
    /// its short press is the click, and a long press let go without a swipe is Hold.
    /// `followsPointer`: the four system swipes follow the pointer on this Mac
    /// (`DockSwipe.isSupported`), so the text says so. The editor passes
    /// `ButtonRemapper.systemSwipesFollowPointerHere`, which is also off while its checkbox is
    /// (`followPointerToggle`): the four are then shortcuts, as the rest of the text already
    /// covers.
    nonisolated static func gestureEditorExplanation(longPress: Bool = false,
                                                     followsPointer: Bool = DockSwipe.isSupported) -> String {
        let swipes = "Mission Control and the Spaces follow the pointer while you hold it, and so does App Exposé, "
            + "each while its trackpad gesture is on. "
        return longPress
            ? "Hold the DPI button until the gesture starts (about a second), then move the mouse up, "
                + "down, left or right. " + (followsPointer ? swipes : "") + "A short press does Click. "
                + "Holding it without moving does Hold when you let go. " + dpiButtonTimingNote
            : "Hold the button and move the mouse up, down, left or right. "
                + (followsPointer ? swipes : "")
                + "Press and release it without moving to click."
    }

    /// Why a gesture on this DPI button can't start the instant it is pressed, said where the
    /// button is set up: the mouse itself only reports it at those two moments (seen on the Cobra
    /// HyperSpeed; Synapse gets nothing earlier either), which no setting changes.
    nonisolated static let dpiButtonTimingNote = "This mouse only reports its DPI button when a short "
        + "press is let go, or about a second into a hold, so nothing can start the instant you press "
        + "it. For a gesture that starts at once, use a side button or the wheel click."

    /// The help under the DPI button's menu. On a mouse with private keys it says how MacRazer
    /// takes the button over while it runs, and gives it back, and how a gesture is made there.
    /// On any other (the Basilisk V3 X) it is the F20 bridge's text, as it always was. Without
    /// an entry to write (`onboardEntry` false, the Cobra by cable) the mouse runs nothing else
    /// itself, so every choice but DPI Cycle needs MacRazer.
    nonisolated static func dpiButtonHelpText(privateKeys: Bool, onboardEntry: Bool = true) -> String {
        guard privateKeys else {
            return "Media and Double Click require MacRazer running with Accessibility and Input Monitoring "
                + "enabled. They reserve F20 while active; select DPI Cycle (default) to restore the original button."
        }
        let needs = onboardEntry
            ? "Media, Double Click, Launchpad, Gesture and keys the mouse can't type itself need MacRazer "
                + "running, with Accessibility and Input Monitoring on. "
            : "On a cable the mouse keeps only its own DPI Cycle, so every other choice needs MacRazer "
                + "running, with Accessibility and Input Monitoring on. "
        return needs + "While one is set, the mouse is switched to a mode where MacRazer handles the DPI "
            + "button while it runs. It goes back to normal when MacRazer quits or DPI Cycle (default) "
            + "is chosen. " + gestureEditorExplanation(longPress: true, followsPointer: false)
    }

    /// The gesture editor's checkbox for `ButtonRemapper.systemSwipesFollowPointer`. Short
    /// enough for one line at the editor's width beside its box.
    nonisolated static let followPointerToggleTitle = "Mission Control and Spaces follow the pointer"

    /// The DPI button's binding and model notes.
    @ViewBuilder private var dpiAndModelNotes: some View {
        if let controller {
            DpiCycleBindingSection(controller: controller, remapper: remapper,
                                   onRecordShortcut: {
                                       recorderError = nil
                                       recordingDpiCycleShortcut = true
                                   },
                                   // Shown once the gesture is saved (`gestureEditorButton`), at
                                   // once when it already was one.
                                   onGesture: { editingGesture = ButtonRemapper.dpiButton })
        }
        if remapper.hasMultiFunctionTrigger { multiFunctionTriggerNote }
        if remapper.hasSideKeypad { sideKeypadNote }
    }

    private func endRecording() {
        recordingButton = nil
        recordingDpiCycleShortcut = false
        recordingSlot = nil
        recorderError = nil
    }

    /// Who the recorded shortcut is for: "DPI Button", "Back (4)", "Button 6, Swipe Up".
    private var recordingTarget: String {
        if recordingDpiCycleShortcut { return ChineseDisplay.label(ButtonRemapper.label(for: ButtonRemapper.dpiButton)) }
        if let slot = recordingSlot, let button = editingGesture {
            return "\(ChineseDisplay.label(ButtonRemapper.label(for: button))), \(ChineseDisplay.label(slot.title))"
        }
        return recordingButton.map { ButtonRemapper.label(for: $0) } ?? ""
    }

    private var recorderOverlay: some View {
        ZStack {
            Color.black.opacity(0.45).onTapGesture { endRecording() }
            VStack(spacing: 14) {
                Text("请按下组合键").font(.system(size: 14, weight: .semibold))
                Text("用于 \(recordingTarget)")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                KeyRecorderView(onCapture: { keyCode, flags, display in
                    let action = RemapAction.keystroke(keyCode: keyCode, modifiers: flags.rawValue, name: display)
                    if let b = recordingButton {
                        remapper.setAction(action, for: b)
                    }
                    if let slot = recordingSlot, let b = editingGesture {
                        remapper.setGestureAction(action, for: slot, of: b)
                    }
                    if recordingDpiCycleShortcut {
                        // The mouse types it itself when it can. Otherwise, on a mouse with
                        // private keys, MacRazer does, through driver mode; the Basilisk takes
                        // only the keys it can type, as before.
                        if let controller, remapper.configureDpiButton(action, controller: controller) {
                            recordingDpiCycleShortcut = false
                            recorderError = nil
                        } else if remapper.supportsDpiPrivateKeys {
                            recorderError = "鼠标无法直接输入此按键，"
                                + "需要授予辅助功能权限。"
                        } else {
                            recorderError = "此鼠标的蓝牙快捷键不支持该按键。"
                        }
                    } else {
                        recordingButton = nil
                        recordingSlot = nil
                    }
                }, onCancel: { endRecording() })
                .frame(height: 46)
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.10)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.razerGreen, lineWidth: 1.5))
                if let recorderError {
                    Text(recorderError).font(.system(size: 10)).foregroundStyle(Color.batteryMid)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button("取消") { endRecording() }
            }
            .padding(20)
            .frame(width: 260)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        }
    }

    /// A gesture button's actions, over the page like the key recorder: Click, Hold where the
    /// button has one (`ButtonRemapper.gestureSlots(of:)`), and the four swipes, then whether
    /// the system swipes follow the pointer where they can (`followPointerToggle`). Each change
    /// is saved as it's made, so Done only closes it.
    private func gestureEditor(_ button: Int) -> some View {
        ZStack {
            Color.black.opacity(0.45).onTapGesture { editingGesture = nil }
            VStack(spacing: 12) {
                VStack(spacing: 4) {
                    Text("\(ChineseDisplay.label(ButtonRemapper.label(for: button))) 手势").font(.system(size: 14, weight: .semibold))
                    Text(ChineseDisplay.help(Self.gestureEditorExplanation(
                        longPress: button == ButtonRemapper.dpiButton && remapper.supportsDpiPrivateKeys,
                        followsPointer: remapper.systemSwipesFollowPointerHere)))
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                VStack(spacing: 0) {
                    ForEach(Array(remapper.gestureSlots(of: button).enumerated()), id: \.element) { index, slot in
                        if index > 0 { Divider().overlay(Color.primary.opacity(0.1)) }
                        HStack(spacing: 8) {
                            Image(systemName: slot.symbol)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Color.razerGreenText)
                                .frame(width: 16)
                            Text(ChineseDisplay.label(slot.title)).font(.system(size: 12, weight: .medium))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                            Spacer(minLength: 6)
                            // A slot's None does nothing: there is no click to let through. The
                            // DPI button of a mouse with private keys offers DPI Cycle beside it.
                            RemapActionMenu(label: remapper.gestureSlotLabel(slot, of: button),
                                            noneTitle: RemapAction.passthrough.label,
                                            leadingChoices: remapper.gestureSlotLeadingChoices(of: button),
                                            ownClick: ButtonRemapper.originalClick(for: button),
                                            onPick: { remapper.setGestureAction($0, for: slot, of: button) },
                                            onRecord: { recorderError = nil; recordingSlot = slot })
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                    }
                }
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
                // Only where the Dock takes these swipes: anywhere else the four are shortcuts
                // whatever it says.
                if DockSwipe.isSupported { followPointerToggle }
                // Esc belongs to the key recorder while it's up, as with the Back button.
                Button("完成") { editingGesture = nil }
                    .keyboardShortcut(isRecording ? nil : KeyboardShortcut.cancelAction)
            }
            .padding(20)
            .frame(width: 320)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
            .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { gestureEditorHeight = $0 }
        }
    }

    /// Whether Mission Control, App Exposé and the Spaces follow the pointer
    /// (`ButtonRemapper.systemSwipesFollowPointer`). One setting for every gesture button, so it
    /// sits under the slots rather than among them. A checkbox: a switch beside the label
    /// wouldn't leave it one line at the editor's width.
    private var followPointerToggle: some View {
        Toggle(isOn: $remapper.systemSwipesFollowPointer) {
            Text(ChineseDisplay.label(Self.followPointerToggleTitle))
                .font(.system(size: 11))
                .fixedSize(horizontal: false, vertical: true)
        }
        .toggleStyle(.checkbox)
        .controlSize(.small)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Esc belongs to the key recorder while it's up: it cancels the recording. And to
            // the gesture editor while that's open: it closes the editor.
            if let onBack {
                BackButton(action: onBack, escapes: !isRecording && gestureEditorButton == nil)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("自定义按键").font(.system(size: 16, weight: .semibold))
                Text("点选按键后选择功能，更改自动保存。")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }
        }
    }

    private var accessibilityBanner: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(remapper.accessibilityGranted ? "无法监听按键" : "需要辅助功能权限", systemImage: "lock.shield")
                .font(.system(size: 13, weight: .medium))
            Text(remapper.accessibilityGranted
                 ? "请在系统设置中检查 MacBasilisk V3X 的辅助功能权限，再点击“重新检查”。"
                 : "请在系统设置的“辅助功能”中启用 MacBasilisk V3X，再点击“重新检查”。")
                .font(.system(size: 11)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("打开辅助功能设置") { remapper.openAccessibilitySettings() }
                RerunButton("重新检查", compact: true) { remapper.refreshAccessibility(prompt: true) }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
    }

    /// Mappings don't fire while the mouse is offline (see `ButtonRemapper.remappingPaused`);
    /// without this note, a working detection row next to non-firing mappings looks broken.
    private var pausedNote: some View {
        HStack(spacing: 8) {
            Image(systemName: "pause.circle").foregroundStyle(Color.batteryMid)
            Text("鼠标离线，重新连接后恢复映射。")
                .font(.system(size: 11)).foregroundStyle(.secondary)
            Spacer()
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.batteryMid.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
    }

    private var detectionHint: some View {
        HStack(spacing: 8) {
            Image(systemName: "cursorarrow.click.2").foregroundStyle(Color.razerGreenText)
            if let b = remapper.lastDetectedButton {
                Text("检测到：\(ChineseDisplay.label(ButtonRemapper.label(for: b)))")
                    .font(.system(size: 12, weight: .medium))
                    .contentTransition(.opacity)
            } else {
                Text("按下鼠标按键以识别…")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
    }

    @ViewBuilder private var buttonList: some View {
        if buttons.isEmpty {
            Text("尚未检测到额外按键，请逐个按下要配置的按键。")
                .font(.system(size: 12)).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 24)
        } else {
            VStack(spacing: 0) {
                ForEach(Array(buttons.enumerated()), id: \.element) { index, button in
                    if index > 0 { Divider().overlay(Color.primary.opacity(0.1)) }
                    buttonRow(button)
                }
            }
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
        }
    }

    private func buttonRow(_ button: Int) -> some View {
        HStack(spacing: 8) {
            Text(ChineseDisplay.label(ButtonRemapper.label(for: button)))
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
            Spacer(minLength: 6)
            // Choosing Gesture… again reopens the editor, with the button's choices kept.
            RemapActionMenu(offersRecording: button == 3, label: remapper.actionLabel(for: button),
                            onPick: { remapper.setAction($0, for: button) },
                            onRecord: { recordingButton = button },
                            onGesture: {
                                remapper.makeGesture(button)
                                editingGesture = button
                            })
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var footer: some View {
        Text("应用运行且鼠标连接时映射生效，"
             + "鼠标离线时暂停。macOS 无法区分点击来自哪只鼠标，"
             + "因此映射会同时作用于其他指针设备的对应按键。"
             + "设置自动保存。")
            .font(.system(size: 10)).foregroundStyle(.tertiary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var sideKeypadNote: some View { modelNote(ChineseDisplay.help(Self.sideKeypadExplanation())) }

    /// The Basilisk V3 X's Multi-function trigger (`RazerDevices.hasMultiFunctionTrigger`).
    private var multiFunctionTriggerNote: some View {
        modelNote("多功能键仍作为板载修饰键，固件不支持通过蓝牙修改。可通过蓝牙配置 DPI 循环切换。")
    }

    /// A note about what one model's buttons can't do, in the page's info style.
    private func modelNote(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle").foregroundStyle(Color.batteryMid)
            Text(text)
                .font(.system(size: 11)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.batteryMid.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
    }
}

/// The actions a button, or one of a gesture's slots, can be set to. One menu for every place
/// that picks an action, so their lists can't drift apart.
private struct RemapActionMenu: View {
    var offersRecording = false
    /// The current action's label, shown as the menu's title.
    let label: String
    /// A button's "None" lets its click through. A gesture slot's does nothing at all.
    var noneTitle = "无（默认）"
    /// The choices at the top of the menu, before Shortcut: None (`noneTitle`) everywhere, and
    /// DPI Cycle beside it in the DPI button's gesture on a mouse with private keys
    /// (`ButtonRemapper.gestureSlotLeadingChoices`).
    var leadingChoices: [RemapAction] = [.passthrough]
    /// The button's own click (`ButtonRemapper.originalClick`), offered under Mouse: a
    /// gesture's slot can't pass the click through, only post it again.
    var ownClick: RemapAction?
    let onPick: (RemapAction) -> Void
    let onRecord: () -> Void
    /// Offers Gesture… when set. Never inside a gesture: one nested in another can't fire.
    var onGesture: (() -> Void)?
    /// More choices under Mouse, after the ones every button has: the DPI button's own
    /// functions (Left Click, Scroll Up, …), which no `RemapAction` names.
    var extraMouseChoices: [RemapMenuChoice] = []
    /// Disables the choices only MacRazer can carry out (Double Click, Media, Launchpad,
    /// Gesture…). For the DPI button while the event tap isn't available: the mouse runs its
    /// other choices.
    var softwareChoicesDisabled = false
    /// Lists Launchpad. Not for the Basilisk's DPI button, whose F20 bridge takes only what it
    /// always has.
    var offersLaunchpad = true
    var width: CGFloat = 150

    private static let middleClick = RemapAction.mouseButton(button: 2, name: "Middle Click")

    @State private var showing = false
    @State private var query = ""
    private struct Choice {
        let group: String
        let name: String
        let enabled: Bool
        let run: () -> Void
    }
    private var choices: [Choice] {
        var list = [Choice]()
        func add(_ group:String, _ name:String, _ enabled:Bool = true, _ run:@escaping () -> Void) {
            list.append(Choice(group:group,name:ChineseDisplay.label(name),enabled:enabled,run:run))
        }
        for a in leadingChoices { add("常用",a == .passthrough ? noneTitle : a.label) { onPick(a) } }
        if let onGesture { add("常用","方向手势",!softwareChoicesDisabled,onGesture) }
        if offersRecording { add("常用","录屏 · 长按设置") { onPick(.screenRecording) } }
        add("常用","录制快捷键…",true,onRecord)
        for p in ButtonRemapper.presets { add("快捷键",p.name) { onPick(p.action) } }
        if offersLaunchpad { add("快捷键",RemapAction.launchpad.label,!softwareChoicesDisabled) { onPick(.launchpad) } }
        add("鼠标","中键单击") { onPick(Self.middleClick) }
        if let ownClick, ownClick != .passthrough, ownClick != Self.middleClick { add("鼠标",ownClick.label) { onPick(ownClick) } }
        add("鼠标","双击",!softwareChoicesDisabled) { onPick(.doubleClick) }
        for c in extraMouseChoices { add("鼠标",c.title,true,c.pick) }
        for m in ButtonRemapper.mediaOptions { add("媒体",m.name,!softwareChoicesDisabled) { onPick(.mediaKey(code:m.code,name:m.name)) } }
        return list.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) || $0.group.contains(query) }
    }
    private var sheet: some View {
        let items = choices
        return VStack(spacing:8) {
            HStack {
                Image(systemName:"magnifyingglass")
                TextField("搜索功能",text:$query).textFieldStyle(.plain)
            }.padding(10).background(Color.primary.opacity(0.07),in:Capsule())
            ScrollView {
                VStack(alignment:.leading,spacing:3) {
                    if items.isEmpty { Text("没有匹配的功能").foregroundStyle(.secondary).padding() }
                    ForEach(Array(items.enumerated()),id: \.offset) { i, c in
                        if i == 0 || c.group != items[i-1].group {
                            Text(c.group).font(.caption).foregroundStyle(.secondary).padding(.leading,9).padding(.top,7)
                        }
                        let active = c.name == ChineseDisplay.label(label) || (c.name == noneTitle && label == "None") || (c.name == "方向手势" && label.hasPrefix("Gesture"))
                        Button {
                            showing = false
                            DispatchQueue.main.async { c.run() }
                        } label: {
                            HStack {
                                Text(c.name)
                                Spacer()
                                if active { Image(systemName:"checkmark") }
                            }.padding(8).contentShape(Rectangle())
                             .background(active ? Color.razerGreen.opacity(0.2) : .clear,in:RoundedRectangle(cornerRadius:10))
                             .hoverHighlight(RoundedRectangle(cornerRadius:10))
                        }.buttonStyle(.plain).disabled(!c.enabled)
                    }
                }
            }
        }.padding(12).frame(width:268,height:385)
    }
    var body: some View {
        Button { query = ""; showing = true } label: {
            HStack {
                Text(ChineseDisplay.label(label)).lineLimit(1).minimumScaleFactor(0.78)
                Spacer(minLength:4)
                Image(systemName:"chevron.down").font(.caption)
            }.padding(.horizontal,12).padding(.vertical,8).frame(width:width).contentShape(Capsule())
        }.buttonStyle(.plain).modifier(GlassControl()).popover(isPresented:$showing) { sheet }
    }
}

/// A choice `RemapActionMenu` adds for something a `RemapAction` can't name.
private struct RemapMenuChoice: Identifiable {
    let title: String
    let pick: () -> Void
    var id: String { title }
}

private extension GestureSlot {
    var symbol: String {
        switch self {
        case .click: "cursorarrow.click"
        case .hold: "cursorarrow.click.badge.clock"
        case .up: "arrow.up"
        case .down: "arrow.down"
        case .left: "arrow.left"
        case .right: "arrow.right"
        }
    }
}

/// Reads the side buttons when the page opens and again whenever the mouse comes back, as a
/// disconnect clears what was read. A background view: the notice is empty until something
/// was found, and an empty view never appears.
private struct SideButtonCheckTrigger: View {
    @ObservedObject var controller: MouseController

    var body: some View {
        Color.clear
            .onAppear { controller.checkSideButtonsIfSupported() }
            .onChangeCompat(of: controller.checksSideButtons) { _, now in if now { controller.checkSideButtonsIfSupported() } }
    }
}

/// Side buttons saved in the mouse to send something else (by Synapse, say), which the
/// remapper can't see as buttons, and a reset that puts them back (`SideButtonReset`).
private struct SideButtonResetNotice: View {
    @ObservedObject var controller: MouseController

    var body: some View {
        if controller.checksSideButtons && controller.remappedSideButtons.isEmpty,
           let done = controller.sideButtonResetDone {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "checkmark.circle").foregroundStyle(.secondary)
                Text(done).font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
        } else if controller.checksSideButtons && !controller.remappedSideButtons.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle").foregroundStyle(Color.batteryMid)
                    Text(SideButtonReset.noticeText(controller.remappedSideButtons,
                                                    activeProfileOnly: !controller.deviceIsBluetooth))
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                HStack(spacing: 8) {
                    Button(controller.isResettingSideButtons ? "正在重置…" : "重置侧键") {
                        controller.resetSideButtons()
                    }
                    .disabled(controller.isResettingSideButtons)
                    if let error = controller.sideButtonResetError {
                        Text(error).font(.system(size: 10)).foregroundStyle(Color.batteryMid)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .font(.system(size: 11))
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.batteryMid.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
        }
    }
}

/// The DPI button, on a mouse that can rebind it over Bluetooth, or whose button driver mode
/// reaches (`ButtonRemapper.DpiButtonSection`). The same menu as every other button. Over
/// Bluetooth the mouse's own functions are added: what the mouse can do itself is written to it
/// (DPI Cycle, its mouse buttons, keys it can type), and anything else is MacRazer's to carry
/// out, through F20 on the Basilisk V3 X or, on a mouse with private keys, through driver mode
/// (`ButtonRemapper.dpiButtonAssignment`). The menu waits for a read of the mouse that parses,
/// and every write reads the button again first. On the Basilisk the choices are the ones its
/// F20 bridge has always offered: no Gesture… and no Launchpad. On a cable (`driverModeOnly`)
/// nothing is read from or written to the button's entry: DPI Cycle (default) is the
/// firmware's, and every other choice is MacRazer's, through driver mode.
private struct DpiCycleBindingSection: View {
    @ObservedObject var controller: MouseController
    @ObservedObject var remapper: ButtonRemapper
    var onRecordShortcut: () -> Void
    /// Opens the gesture editor on the DPI button.
    var onGesture: () -> Void

    /// The mouse's functions offered under Mouse besides Middle Click, which every menu has.
    private static let firmwareMouseBindings = BLEProtocol.DPIButtonBinding.allCases.filter {
        $0.buttonID != nil && $0 != .middleClick
    }

    private var section: ButtonRemapper.DpiButtonSection? {
        ButtonRemapper.dpiButtonSection(pid: controller.deviceID, bluetooth: controller.deviceIsBluetooth)
    }

    private var menuLabel: String {
        // On a cable the firmware's DPI Cycle is all the entry holds, under any action.
        if section == .driverModeOnly { return remapper.dpiCycleLabel(for: .dpiCycle) }
        return controller.dpiCycleButtonBinding.map { remapper.dpiCycleLabel(for: $0) }
            ?? (controller.isUpdatingDpiCycleButton ? "正在读取…" : "从鼠标读取…")
    }

    /// The menu can't be used yet: over Bluetooth until the entry has been read, and on a cable
    /// while no permission lets MacRazer carry out anything and none is saved to clear.
    private var menuDisabled: Bool {
        guard section == .onboardEntry else {
            return !remapper.remappingPermissionsGranted && remapper.dpiCycleSoftwareAction == nil
        }
        return controller.isUpdatingDpiCycleButton || controller.dpiCycleButtonBinding == nil
    }

    var body: some View {
        if let section {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text(ChineseDisplay.label(ButtonRemapper.label(for: ButtonRemapper.dpiButton))).font(.system(size: 12, weight: .medium))
                    Spacer(minLength: 6)
                    // None is DPI Cycle (default), which writes the button's factory function back
                    // over Bluetooth, and on a cable gives the button back to the firmware.
                    RemapActionMenu(label: menuLabel, noneTitle: BLEProtocol.DPIButtonBinding.dpiCycle.label,
                                    onPick: { remapper.configureDpiButton($0, controller: controller) },
                                    onRecord: onRecordShortcut,
                                    onGesture: remapper.supportsDpiPrivateKeys ? {
                                        if remapper.makeDpiGesture(controller: controller) { onGesture() }
                                    } : nil,
                                    extraMouseChoices: section == .onboardEntry
                                        ? Self.firmwareMouseBindings.map { binding in
                                            RemapMenuChoice(title: binding.label) {
                                                remapper.configureDpiCycle(binding, controller: controller)
                                            }
                                        } : [],
                                    softwareChoicesDisabled: !remapper.remappingPermissionsGranted,
                                    offersLaunchpad: remapper.supportsDpiPrivateKeys,
                                    width: 190)
                    .disabled(menuDisabled)
                }
                Text(ChineseDisplay.help(RemapView.dpiButtonHelpText(privateKeys: remapper.supportsDpiPrivateKeys,
                                                 onboardEntry: section == .onboardEntry)))
                    .font(.system(size: 10)).foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)

                if remapper.dpiCycleSoftwareAction != nil {
                    HStack {
                        Text(remapper.dpiActionStatus).font(.system(size: 10)).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer()
                        if remapper.dpiActionNeedsInputMonitoring {
                            Button("输入监控") {
                                // Asked first, so MacRazer is in the list the pane opens on.
                                ButtonRemapper.askForInputMonitoring()
                                SystemSettingsPanes.openInputMonitoring()
                            }
                                .font(.system(size: 10))
                        }
                    }
                    // Input Monitoring turned on while MacRazer runs takes effect only in a new
                    // run (`DpiDriverModeNeed.needsReopen`). The reopen quits as Quit does, so
                    // the DPI button's driver mode is put back first.
                    if remapper.dpiActionNeedsReopen {
                        HStack(spacing: 8) {
                            Button("重新打开 MacBasilisk V3X") { remapper.reopenApp() }
                                .font(.system(size: 10))
                            if remapper.reopenFailed {
                                Text(ButtonRemapper.reopenFailedText).font(.system(size: 10))
                                    .foregroundStyle(Color.batteryMid)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }

                // The entry's read and its errors are Bluetooth's: a cable has no entry to read.
                if section == .onboardEntry {
                    if let error = controller.dpiCycleButtonError {
                        HStack(spacing: 8) {
                            Text(error).font(.system(size: 10)).foregroundStyle(Color.batteryMid)
                            // The menu needs a read it understands; this is the one write that
                            // doesn't (`MouseController.offersDpiCycleRestore`).
                            if controller.dpiCycleButtonRestorable {
                                Button("恢复 DPI 循环切换") { remapper.configureDpiButton(.dpiCycle, controller: controller) }
                                    .font(.system(size: 10))
                                    .disabled(controller.isUpdatingDpiCycleButton)
                            }
                            RerunButton("重试", compact: true) { controller.refreshDpiCycleButtonBinding() }.font(.system(size: 10))
                        }
                    } else if controller.dpiCycleButtonBinding == nil {
                        Button("读取按键分配") { controller.refreshDpiCycleButtonBinding() }
                            .font(.system(size: 10))
                            .disabled(controller.isUpdatingDpiCycleButton)
                    }
                }
            }
            .padding(12)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
            // A read only: nothing is written until a choice is made in the menu.
            .onAppear { if section == .onboardEntry { controller.refreshDpiCycleButtonBinding() } }
        }
    }
}

/// Captures a single raw key combination (virtual keyCode + modifiers) for the recorder.
struct KeyRecorderView: NSViewRepresentable {
    var onCapture: (UInt16, CGEventFlags, String) -> Void
    var onCancel: (() -> Void)? = nil

    func makeNSView(context: Context) -> NSView {
        let v = RecorderNSView()
        v.onCapture = onCapture
        v.onCancel = onCancel
        return v
    }
    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { nsView.window?.makeFirstResponder(nsView) }
    }
}

final class RecorderNSView: NSView {
    var onCapture: ((UInt16, CGEventFlags, String) -> Void)?
    var onCancel: (() -> Void)?
    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) { capture(event) }
    override func performKeyEquivalent(with event: NSEvent) -> Bool { capture(event); return true }

    static func storedFlags(_ modifiers: NSEvent.ModifierFlags) -> CGEventFlags {
        var flags = CGEventFlags()
        if modifiers.contains(.command) { flags.insert(.maskCommand) }
        if modifiers.contains(.shift) { flags.insert(.maskShift) }
        if modifiers.contains(.control) { flags.insert(.maskControl) }
        if modifiers.contains(.option) { flags.insert(.maskAlternate) }
        if modifiers.contains(.function) { flags.insert(.maskSecondaryFn) }
        if modifiers.contains(.numericPad) { flags.insert(.maskNumericPad) }
        return flags
    }

    private func capture(_ event: NSEvent) {
        let flags = Self.storedFlags(event.modifierFlags)
        // A bare Escape is the universal "get me out" key — cancel the recording rather
        // than binding the mouse button to ⎋. (⌘⎋ etc. still record normally.)
        if event.keyCode == 53, flags.isEmpty {
            onCancel?()
            return
        }
        onCapture?(event.keyCode, flags, Self.display(event))
    }

    private static func display(_ event: NSEvent) -> String {
        var s = ""
        if event.modifierFlags.contains(.control) { s += "⌃" }
        if event.modifierFlags.contains(.option) { s += "⌥" }
        if event.modifierFlags.contains(.shift) { s += "⇧" }
        if event.modifierFlags.contains(.command) { s += "⌘" }
        s += keyName(event)
        return s
    }

    private static func keyName(_ event: NSEvent) -> String {
        switch event.keyCode {
        case 123: return "←"; case 124: return "→"; case 125: return "↓"; case 126: return "↑"
        case 36: return "↩"; case 48: return "⇥"; case 49: return "Space"; case 53: return "⎋"
        case 51: return "⌫"; case 117: return "⌦"
        default:
            let c = (event.charactersIgnoringModifiers ?? "").uppercased()
            return c.isEmpty ? "Key\(event.keyCode)" : c
        }
    }
}
