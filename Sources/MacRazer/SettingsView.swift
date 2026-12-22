// SPDX-License-Identifier: GPL-2.0-or-later
// Modified for MacBasilisk V3X by liuru96 on 2026-12-22.
// Part of MacRazer, a control app for Razer mice on macOS. See LICENSE and NOTICE.md.

import SwiftUI
import MacRazerHoliday

/// One page of the Settings window, picked in its sidebar.
enum SettingsPane: String, CaseIterable, Identifiable {
    case general, privacy, appearance, updates

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "通用"
        case .privacy: return "隐私"
        case .appearance: return "外观"
        case .updates: return "更新"
        }
    }

    var symbol: String {
        switch self {
        case .general: return "slider.horizontal.3"
        case .privacy: return "hand.raised.fill"
        case .appearance: return "circle.lefthalf.filled"
        case .updates: return "arrow.down"
        }
    }

    var tint: Color {
        switch self {
        case .general: return Color(nsColor: .systemGray)
        case .privacy: return Color(nsColor: .systemBlue)
        case .appearance: return Color(nsColor: .systemPurple)
        case .updates: return Color(nsColor: .systemGreen)
        }
    }
}

/// App-level settings, in a real window rather than another card in the popover.
///
/// The popover is for the *mouse* — DPI, polling, lighting, battery. These are settings for
/// MacRazer itself, they're set once and rarely revisited, and they need room to explain
/// themselves (what "install automatically" actually does, why the login item is unavailable
/// from a mounted disk image).
///
/// A sidebar of pages, like System Settings, in a window that keeps one size whichever page is
/// showing. All of it stacked in one column ran taller than a small laptop screen.
struct SettingsView: View {
    @ObservedObject var controller: MouseController
    @ObservedObject var launchAtLogin: LaunchAtLogin
    @ObservedObject var updateChecker: UpdateChecker
    /// Closes the window, for Escape and ⌘W. Not optional, for the same reason as
    /// `AboutView.onDone`: a defaulted no-op ships shortcuts that do nothing and compiles fine.
    var onDone: () -> Void
    /// Called when "install automatically" is switched, so the owner can act on an update that
    /// is *already* known — the one moment the user is watching for the setting to do
    /// something, and the moment none of the other triggers fire.
    var onAutoInstallChanged: (() -> Void)?
    /// The crash window's "Don't Ask Again" writes the same key, so this is how to undo it.
    @AppStorage(CrashLogScanner.offerKey) private var offerCrashReports = true
    @ObservedObject var appearance: AppearanceSettings = .shared
    @ObservedObject var scrolling: ScrollSettings = .shared
    @ObservedObject var usageStats: UsageStats = .shared
    @ObservedObject var supportPrompt: SupportPrompt = .shared
    /// The December decorations' switch, shown in Appearance only in season.
    @ObservedObject private var holiday: Holiday = .shared
    @ObservedObject private var wrapUp: HolidayWrapUp = .shared
    /// The Santa leaderboard, for its row in Privacy once joined.
    @ObservedObject private var leaderboard: HolidayLeaderboard = .shared
    @State var pane: SettingsPane = .general
    @State private var confirmingDelete = false
    @State private var hoveredPane: SettingsPane?
    @State private var tipHovered = false

    /// The window's one size. Fixed so switching pages doesn't make the window jump; a page
    /// with more than fits scrolls instead.
    static let size = CGSize(width: 780, height: 540)
    private static let sidebarWidth: CGFloat = 210
    /// The title bar's height. The content runs up under it, so the sidebar can start under
    /// the traffic lights and the page title can sit level with them.
    private static let titleBarHeight: CGFloat = 52

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            detail
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .ignoresSafeArea()
        .background(closeShortcuts)
        // The elves' game runs while this window is on screen.
        .holidayGameSurface(.settings)
        // The login switch mirrors the system's registration, which the user can change in
        // System Settings while this window sits open in the background.
        .onAppear {
            launchAtLogin.refresh()
            scrolling.refreshAccessibility()
        }
    }

    /// Privacy only exists in a build that can send stats: see `WorkerEndpoint`.
    private var panes: [SettingsPane] {
        SettingsPane.allCases.filter { $0 != .privacy || usageStats.isAvailable }
    }

    /// The page actually shown: one the sidebar lists, so a `pane` passed in for a page this
    /// build doesn't have falls back to General rather than showing a page with no entry.
    private var shownPane: SettingsPane {
        panes.contains(pane) ? pane : .general
    }

    /// The window has no Done button any more, as macOS settings windows don't: changes apply
    /// as they're made. These keep the keyboard ways out. ⌘W needs its own, because a menu bar
    /// app has no File menu to supply it.
    private var closeShortcuts: some View {
        ZStack {
            Button("关闭", action: onDone).keyboardShortcut(.cancelAction)
            Button("关闭", action: onDone).keyboardShortcut("w")
        }
        .opacity(0)
        .frame(width: 0, height: 0)
        .accessibilityHidden(true)
    }

    // MARK: Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(panes) { sidebarItem($0) }
            Spacer(minLength: 12)
            tipButton
            Text("免费使用，利用业余时间开发。")
                .font(.system(size: 11)).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
                .padding(.bottom, 8)
            versionFooter
        }
        .padding(.top, Self.titleBarHeight)
        .padding([.horizontal, .bottom], 10)
        .frame(width: Self.sidebarWidth)
        .frame(maxHeight: .infinity)
        .background(Color.primary.opacity(0.04))
        // Elves peek out of the sidebar too: by the divider or along the bottom, never the
        // top, where the traffic lights are.
        .holidayPeekSpot(.settings, cornerRadius: 0, edges: [.trailing, .bottom])
        // The window is kept when closed, and closing it under the pointer never sends the
        // hover's end: without this the item would still be lit when Settings reopens.
        .onDisappear { hoveredPane = nil; tipHovered = false }
    }

    private func sidebarItem(_ item: SettingsPane) -> some View {
        let selected = shownPane == item
        return Button {
            pane = item
        } label: {
            HStack(spacing: 9) {
                iconChip(item.symbol, tint: item.tint, size: 22)
                Text(item.title).font(.system(size: 13))
                Spacer(minLength: 0)
                // Same signal as the dot on the menu bar icon, on the page that can act on it.
                // Only while there's something to do: once an install starts, the footer
                // below shows where it stands instead.
                if item == .updates, updateChecker.latestVersion != nil, !updateChecker.isBusy {
                    Text("1")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color.black.opacity(0.85))
                        .frame(minWidth: 18, minHeight: 18)
                        .background(Color.razerGreen, in: Capsule())
                        .accessibilityLabel("有可用更新")
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .foregroundStyle(selected ? Color.primary : Color.primary.opacity(0.85))
            .background(Color.primary.opacity(selected ? 0.10 : hoveredPane == item ? 0.05 : 0),
                        in: RoundedRectangle(cornerRadius: 7))
            .contentShape(RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.plain)
        .onHover { hoveredPane = $0 ? item : (hoveredPane == item ? nil : hoveredPane) }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var tipButton: some View {
        Link(destination: ProjectLinks.tip) {
            HStack(spacing: 7) {
                Image(systemName: "heart.fill").foregroundStyle(Color(nsColor: .systemPink))
                Text("赞赏原作者 SorcRR").foregroundStyle(.primary)
            }
            .font(.system(size: 12.5, weight: .medium))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(Color.primary.opacity(tipHovered ? 0.11 : 0.06), in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.primary.opacity(tipHovered ? 0.16 : 0.10)))
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .onHover { tipHovered = $0 }
        .help("MacBasilisk V3X 是一款利用业余时间开发的免费应用")
    }

    /// What's installed and where updating stands, always the same three lines high — version,
    /// status, and a slot for an action, empty when there's nothing to do — so the tip button
    /// above it never moves as the state changes.
    private var versionFooter: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                Text(updateChecker.phase == .needsRestart
                     ? "已安装 MacBasilisk V3X \(updateChecker.latestVersion ?? updateChecker.currentVersion)"
                     : "MacBasilisk V3X \(updateChecker.currentVersion)")
                    .font(.system(size: 11.5, weight: .medium))
                footerStatus
                    .font(.system(size: 11.5))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            footerAction
                .frame(height: 24, alignment: .leading)
        }
        .padding(.horizontal, 6)
        .padding(.top, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { Divider() }
    }

    /// The phase first: a background check can run during any of them, and "正在检查…" must
    /// not cover "Quit and reopen", the one instruction left to give.
    @ViewBuilder private var footerStatus: some View {
        switch updateChecker.phase {
        case .downloading(let real):
            PacedDownloadFraction(real: real, startedAt: updateChecker.downloadStartedAt) { f in
                Text("正在下载 \(updateChecker.latestVersion ?? "update")… \(Int(f * 100))%")
                    .foregroundStyle(.secondary)
            }
        case .installing: Text("正在安装…").foregroundStyle(.secondary)
        case .restarting: Text("正在重启…").foregroundStyle(.secondary)
        case .needsRestart: Text("退出并重新打开后生效。").foregroundStyle(.secondary)
        case .idle:
            if updateChecker.isChecking {
                Text("正在检查…").foregroundStyle(.secondary)
            } else if updateChecker.downloadError != nil {
                Text("更新安装失败。").foregroundStyle(Color.batteryLow)
            } else if let latest = updateChecker.latestVersion {
                HStack(spacing: 5) {
                    Circle().fill(Color.razerGreenBright).frame(width: 6, height: 6)
                    Text("有新版本 \(latest)")
                }
                .foregroundStyle(Color.razerGreenText)
            } else {
                Text("已是最新版本").foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private var footerAction: some View {
        switch updateChecker.phase {
        case .downloading(let real):
            PacedDownloadFraction(real: real, startedAt: updateChecker.downloadStartedAt) { f in
                ProgressView(value: f).progressViewStyle(.linear).tint(.razerGreen)
            }
        case .installing, .restarting:
            ProgressView().progressViewStyle(.linear).tint(.razerGreen)
        case .needsRestart:
            // Not "Restart": the app already tried to start the new copy and couldn't, which
            // is how it got here. Quitting is the one step left that the user has to take.
            Button("退出 MacBasilisk V3X") { NSApplication.shared.terminate(nil) }
                .controlSize(.small)
        case .idle:
            // Up to date leaves the slot empty: checking by hand is on the Updates page. A
            // failed install still gets a way to try again from here.
            if updateChecker.latestVersion != nil {
                installButton
            } else if updateChecker.downloadError != nil {
                checkNowButton
            }
        }
    }

    /// "下载" where the app can't replace itself: the same call then fetches the DMG and
    /// opens it, so the button never promises an install it can't do.
    private var installButton: some View {
        Button(updateChecker.canInstallInPlace ? "立即安装" : "下载") {
            Task { await updateChecker.downloadAndInstall() }
        }
        .controlSize(.small)
        .buttonStyle(RazerProminentButtonStyle())
    }

    private var checkNowButton: some View {
        Button {
            Task { await updateChecker.checkForUpdatesNow(userRequested: true) }
        } label: {
            if updateChecker.isChecking {
                ProgressView().controlSize(.small)
            } else {
                Text("检查更新")
            }
        }
        .controlSize(.small)
        // `checkForUpdatesNow` returns immediately while an install runs; without `isBusy`
        // here the button would depress and do nothing, which reads as broken.
        .disabled(updateChecker.isChecking || updateChecker.isBusy)
    }

    // MARK: Pages

    private var detail: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(shownPane.title)
                .font(.system(size: 20, weight: .semibold))
                .frame(height: Self.titleBarHeight, alignment: .bottom)
                .padding(.horizontal, 28)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    switch shownPane {
                    case .general: generalPage
                    case .privacy: privacyPage
                    case .appearance: appearancePage
                    case .updates: updatesPage
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 14)
                .padding(.bottom, 22)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder private var generalPage: some View {
        settingsGroup("启动") {
            launchAtLoginRow
        }
        settingsGroup("滚动") {
            reverseScrollingRow
        }
        // Hidden for a connected mouse with no lights MacRazer can dim.
        if !controller.connected || (controller.deviceHasLighting && controller.lightHasBrightness) {
            settingsGroup("灯光") {
                lightsOffWithDisplayRow
            }
        }
        settingsGroup("菜单栏与声音") {
            // Hidden rather than disabled for a mouse with no battery: there is no
            // percentage to show, so the switch would be a promise about nothing.
            if controller.deviceHasBattery {
                batteryPercentRow
                rowDivider
            }
            connectionSoundsRow
        }
        settingsGroup("参与改进") {
            // Hidden while there's nowhere to send a report; see `CrashReporting`.
            if CrashReporting.isAvailable {
                crashReportsRow
                rowDivider
            }
            supportPromptRow
        }
    }

    @ViewBuilder private var privacyPage: some View {
        settingsGroup {
            usageStatsRow
        }
        settingsGroup {
            deleteDataRow
        }
        // Once joined: the leaderboard's name, and leaving it. Through January too, and with
        // the decorations switched off remotely: leaving must always be possible.
        if leaderboard.canLeave {
            settingsGroup("圣诞排行榜") {
                HolidayPrivacyRow()
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
            }
        }
    }

    @ViewBuilder private var appearancePage: some View {
        settingsGroup {
            themeRow
            rowDivider
            glassRow
            rowDivider
            twoColumnsRow
        }
        // In season, the switch for the December decorations. In January, after the wrap-up
        // first showed, a week's link back to its form.
        let feedbackLink = wrapUp.showsFeedbackLink(days: HolidayWrapUp.settingsLinkDays)
        if holiday.showsSettingsRow || feedbackLink {
            settingsGroup("节日") {
                VStack(alignment: .leading, spacing: 10) {
                    if holiday.showsSettingsRow { HolidaySettingsRow() }
                    if feedbackLink { HolidayFeedbackLink(days: HolidayWrapUp.settingsLinkDays) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
        }
    }

    @ViewBuilder private var updatesPage: some View {
        settingsGroup {
            autoInstallRow
            rowDivider
            versionRow
        }
    }

    // MARK: Rows

    private var reverseScrollingRow: some View {
        settingRow(
            symbol: "arrow.up.arrow.down", tint: .teal,
            title: "反转雷蛇鼠标的滚动方向",
            detail: "反转滚轮和横向滚动方向，不影响触控板和其他鼠标。需要保持应用运行。",
            isOn: Binding(get: { scrolling.enabled }, set: { scrolling.setEnabled($0) }),
            enabled: scrolling.sourceIdentificationAvailable
        ) {
            if !scrolling.sourceIdentificationAvailable {
                sectionNote("当前 macOS 版本不支持反转滚动。", color: .batteryMid)
            } else if scrolling.enabled && !scrolling.accessibilityGranted {
                sectionNote("请允许辅助功能以反转滚动。", color: .batteryMid)
                HStack {
                    Button("打开设置") { SystemSettingsPanes.openAccessibility() }
                    RerunButton("重新检查", compact: true) { scrolling.refreshAccessibility(prompt: true) }
                }
                .font(.system(size: 11))
                .buttonStyle(.bordered)
            } else if scrolling.enabled && controller.connected && !scrolling.eventTapAvailable {
                sectionNote("无法启用反转滚动，请检查辅助功能权限后重试。", color: .batteryMid)
                RerunButton("重新检查", compact: true) { scrolling.refreshAccessibility() }
                    .font(.system(size: 11))
            }
        }
    }

    private var launchAtLoginRow: some View {
        settingRow(
            symbol: "power", tint: Color(nsColor: .systemGray),
            title: "登录时启动 MacBasilisk V3X",
            detail: "重启电脑后自动在菜单栏显示，无需手动打开。",
            isOn: Binding(get: { launchAtLogin.isEnabled }, set: { launchAtLogin.setEnabled($0) }),
            enabled: launchAtLogin.isSupported
        ) {
            // Shown rather than hidden when unavailable: running straight from the disk image
            // is a real thing people do, and "why is this switch dead" deserves an answer.
            if !launchAtLogin.isSupported {
                sectionNote("请先将 MacBasilisk V3X 移到“应用程序”文件夹。"
                     + "推出磁盘映像后，其中的登录项将失效。")
            } else if let error = launchAtLogin.lastError {
                sectionNote(error, color: .batteryLow)
            } else if launchAtLogin.needsApproval {
                Button("在登录项中允许 MacBasilisk V3X…") { launchAtLogin.openLoginItemsSettings() }
                    .buttonStyle(.plain).font(.system(size: 11))
                    .foregroundStyle(Color.razerGreenText)
            }
        }
    }

    private var lightsOffWithDisplayRow: some View {
        settingRow(
            symbol: "moon.fill", tint: Color(nsColor: .systemIndigo),
            title: "显示器休眠时关闭鼠标灯光",
            detail: "显示器休眠时熄灭鼠标灯光，唤醒后恢复原亮度。",
            isOn: Binding(get: { controller.lightsOffWithDisplay },
                          set: { controller.lightsOffWithDisplay = $0 })
        ) {
            if controller.lightsOffWithDisplay && controller.lightsOffWakesDisplay {
                sectionNote("关闭灯光会唤醒这台 Mac 的显示器，已暂停此功能。"
                            + "下次启动时将重试。", color: .batteryMid)
            }
        }
    }

    private var connectionSoundsRow: some View {
        settingRow(
            symbol: "speaker.wave.2.fill", tint: Color(nsColor: .systemPink),
            title: "连接提示音",
            detail: "连接或断开鼠标时播放声音。",
            isOn: Binding(get: { controller.connectionSoundsEnabled },
                          set: { controller.connectionSoundsEnabled = $0 })
        )
    }

    private var batteryPercentRow: some View {
        settingRow(
            symbol: CompatSymbol.battery75, tint: Color(nsColor: .systemGreen),
            title: "菜单栏显示电量百分比",
            detail: "关闭后仅显示鼠标图标，节省菜单栏空间。",
            isOn: Binding(get: { controller.showPercentInMenuBar },
                          set: { controller.showPercentInMenuBar = $0 })
        )
    }

    /// A compact segmented control of its own beside the text, as in the design: the system one
    /// is wide enough there to leave the note one word wide.
    private var themeRow: some View {
        HStack(alignment: .center, spacing: 12) {
            iconChip("circle.lefthalf.filled", tint: Color(nsColor: .systemPurple))
            VStack(alignment: .leading, spacing: 2) {
                Text("主题").font(.system(size: 13, weight: .medium))
                sectionNote("“跟随系统”与 macOS 一致。“雷蛇绿”始终使用深色。")
            }
            Spacer(minLength: 8)
            themeSegments
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var themeSegments: some View {
        HStack(spacing: 2) {
            ForEach(PopoverTheme.allCases) { theme in
                let on = appearance.theme == theme
                Button { appearance.theme = theme } label: {
                    Text(theme.title)
                        .font(.system(size: 12))
                        .foregroundStyle(on ? Color.primary : Color.primary.opacity(0.75))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.primary.opacity(on ? 0.18 : 0), in: RoundedRectangle(cornerRadius: 6))
                        .contentShape(RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Color.black.opacity(0.18), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.primary.opacity(0.14)))
        .fixedSize()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("主题")
    }

    private var glassRow: some View {
        settingRow(
            symbol: CompatSymbol.dropHalfFull, tint: Color(nsColor: .systemTeal),
            title: "玻璃效果",
            detail: "开启后可透过面板和窗口看到桌面。"
                + "关闭后使用纯色背景，文字更易阅读。",
            isOn: $appearance.glass
        )
    }

    private var twoColumnsRow: some View {
        settingRow(
            symbol: "rectangle.split.2x1", tint: Color(nsColor: .systemIndigo),
            title: "双栏面板",
            detail: "左侧显示电量和 DPI，右侧显示设置。"
                + "小屏幕默认开启。连接雷蛇键盘、鼠标垫或底座时始终开启。",
            isOn: $appearance.twoColumns
        )
    }

    private var crashReportsRow: some View {
        settingRow(
            symbol: "exclamationmark.triangle.fill", tint: Color(nsColor: .systemOrange),
            title: "询问是否发送崩溃报告",
            detail: "意外退出后，下次启动时询问是否发送报告。"
                + "发送前可查看完整内容。",
            isOn: $offerCrashReports
        )
    }

    private var supportPromptRow: some View {
        settingRow(
            symbol: "computermouse.fill", tint: Color(nsColor: .systemBlue),
            title: "邀请我参与鼠标测试",
            detail: "连接尚未完全支持的雷蛇鼠标，"
                + "或需要测试其他连接方式时，询问是否参与简短测试。"
                + "也可随时右键点击菜单栏图标开始测试。",
            isOn: $supportPrompt.isEnabled
        )
    }

    private var usageStatsRow: some View {
        settingRow(
            symbol: "chart.bar.fill", tint: Color(nsColor: .systemPurple),
            title: "共享匿名使用统计",
            detail: "安装、更新或连接新鼠标时，发送鼠标型号、应用版本和 macOS 版本，"
                + "帮助开发者决定优先支持哪些鼠标。",
            isOn: Binding(get: { usageStats.consent == .granted }, set: { usageStats.setConsent($0) })
        ) {
            ClickableDisclosure("发送内容") {
                UsageStatsJSON(ping: usageStats.preview)
                    .padding(.top, 4)
            }
            .font(.system(size: 11.5, weight: .medium))
            if let status = usageStatsStatus {
                sectionNote(status)
            }
        }
    }

    private var usageStatsStatus: String? {
        guard usageStats.consent == .granted else { return nil }
        guard let sent = usageStats.lastSentAt else { return "尚未发送。下次启动或连接鼠标时发送。" }
        // The formatter says "in 0 seconds" for a moment ago.
        let when = Date().timeIntervalSince(sent) < 60
            ? "刚刚" : Self.relativeDate.localizedString(for: sent, relativeTo: Date())
        return "上次发送：\(when)" + (usageStats.lastSentVersion.map { "，版本 \($0)。" } ?? ".")
    }

    /// Always offered, even with nothing sent from this install: a reinstall keeps the same ID,
    /// so the server may still have this Mac from before.
    private var deleteDataRow: some View {
        HStack(spacing: 12) {
            iconChip("trash.fill", tint: Color(nsColor: .systemRed))
            VStack(alignment: .leading, spacing: 2) {
                Text("删除已存数据").font(.system(size: 13, weight: .medium))
                sectionNote(deletionNote)
            }
            Spacer(minLength: 12)
            Button("删除我的数据…") { confirmingDelete = true }
                .controlSize(.small)
                .disabled(usageStats.deletion == .deleting)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .confirmationDialog("删除这台 Mac 的使用统计？", isPresented: $confirmingDelete,
                            titleVisibility: .visible) {
            Button("删除", role: .destructive) { Task { await usageStats.deleteMyData() } }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将从服务器删除本机标识并关闭共享。"
                + "匿名计数会保留，无法关联到你。")
        }
    }

    private var deletionNote: String {
        switch usageStats.deletion {
        case .deleting: return "正在删除…"
        case .deleted: return "已从服务器删除本机标识。"
        case .willRetry: return "无法连接服务器。每次启动和连接鼠标时将重试。"
        case .idle: return "从服务器删除本机标识并关闭共享。"
            + "匿名计数会保留，无法关联到你。"
        }
    }

    private var autoInstallRow: some View {
        settingRow(
            symbol: "arrow.down.circle.fill", tint: Color(nsColor: .systemGreen),
            title: "自动安装更新",
            detail: "有新版本时自动下载、替换并重启。"
                + "面板打开时不会安装。",
            isOn: Binding(
                get: { updateChecker.autoInstallEnabled },
                set: { updateChecker.autoInstallEnabled = $0; onAutoInstallChanged?() }
            ),
            enabled: updateChecker.canInstallInPlace
        ) {
            if !updateChecker.canInstallInPlace {
                sectionNote("定制版仅检查自己的 GitHub 发布页，不自动安装。")
            } else if !updateChecker.autoInstallEnabled {
                sectionNote("关闭后，菜单栏图标会显示圆点，面板内也会提示更新。")
            }
        }
    }

    /// The one non-toggle row here: what you're running, when it was last checked, and a way
    /// to ask again. The sidebar's footer has the short form of the same thing.
    private var versionRow: some View {
        HStack(spacing: 12) {
            iconChip("arrow.clockwise", tint: Color(nsColor: .systemGray))
            VStack(alignment: .leading, spacing: 2) {
                Text("版本 \(updateChecker.currentVersion)")
                    .font(.system(size: 13, weight: .medium))
                if case .downloading(let real) = updateChecker.phase, !updateChecker.isChecking {
                    PacedDownloadFraction(real: real, startedAt: updateChecker.downloadStartedAt) { f in
                        sectionNote("正在下载更新… \(Int(f * 100))%")
                    }
                } else {
                    sectionNote(checkStatusText)
                }
            }
            Spacer(minLength: 12)
            // An update is available: this page is where the app puts everything about
            // updating, so it should be able to do it rather than send the user to the popover.
            if updateChecker.latestVersion != nil, !updateChecker.isBusy {
                installButton
            }
            checkNowButton
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    /// Built once for the process: formatter construction resolves a locale and a calendar,
    /// and this is read from a view body that re-renders on every publish from three observed
    /// objects — including the controller's battery sample every ~15s.
    private static let relativeDate = RelativeDateTimeFormatter()

    private var checkStatusText: String {
        if updateChecker.isChecking { return "正在检查…" }
        switch updateChecker.phase {
        // Drawn paced, by the caller; this is only the fallback.
        case .downloading(let f): return "正在下载更新… \(Int(f * 100))%"
        case .installing: return "正在安装更新…"
        case .restarting: return "正在重启以使用新版本…"
        case .needsRestart: return "更新已安装，请退出并重新打开 MacBasilisk V3X。"
        case .idle: break
        }
        if let latest = updateChecker.latestVersion {
            // Don't tell someone to go and do a thing the app is about to do for them.
            return updateChecker.autoInstallEnabled
                ? "新版本 \(latest) 即将自动安装。"
                : "有新版本 \(latest)。"
        }
        guard let last = updateChecker.lastCheckedAt else {
            return "尚未检查。每隔几小时自动检查一次。"
        }
        return "已是最新版本。上次检查：\(Self.relativeDate.localizedString(for: last, relativeTo: Date()))。"
    }

    // MARK: Building blocks

    /// Rows on one rounded panel, with an optional small heading above it — the grouped style
    /// System Settings uses. Rows draw their own padding; `rowDivider` goes between them.
    private func settingsGroup<Content: View>(_ heading: String? = nil,
                                              @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let heading {
                Text(heading.uppercased())
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .kerning(0.5)
                    .padding(.leading, 4)
            }
            VStack(alignment: .leading, spacing: 0) { content() }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.primary.opacity(0.08)))
                // Elves and Little Krampus peek out of the groups in December.
                .holidayPeekSpot(.settings, cornerRadius: 10)
        }
    }

    /// Inset to start under the row's text rather than its icon, as System Settings does.
    private var rowDivider: some View {
        Divider().padding(.leading, 52)
    }

    /// The small coloured square each setting and page carries.
    private func iconChip(_ symbol: String, tint: Color, size: CGFloat = 26) -> some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.5, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(tint, in: RoundedRectangle(cornerRadius: size * 0.27))
            .accessibilityHidden(true)
    }

    /// A labelled switch with its icon, its explanation underneath, and an optional slot for a
    /// caption that only appears in some states (unavailable, needs approval, failed).
    private func settingRow<Extra: View>(
        symbol: String, tint: Color, title: String, detail: String, isOn: Binding<Bool>,
        enabled: Bool = true, @ViewBuilder extra: () -> Extra = { EmptyView() }
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            iconChip(symbol, tint: tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .medium))
                sectionNote(detail)
                extra()
            }
            Spacer(minLength: 12)
            Toggle(title, isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(.razerGreen)
                .controlSize(.small)
                .disabled(!enabled)
                .padding(.top, 3)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .opacity(enabled ? 1 : 0.55)
    }
}
