// SPDX-License-Identifier: GPL-2.0-or-later
// Modified for MacBasilisk V3X by liuru96 on 2026-12-22.
// Part of MacRazer, a control app for Razer mice on macOS. See LICENSE and NOTICE.md.

import AppKit
import SwiftUI

/// The question for a new install (and, a week after it was closed unanswered, once more): share usage stats or not. Shows this Mac's real
/// values, so the answer is about something concrete. Existing users get the same question as
/// a card in the Updated window instead (`UsageStatsCard`).
struct UsageStatsConsentView: View {
    @ObservedObject var stats: UsageStats
    /// Not optional, for the same reason as `AboutView.onDone`.
    var onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13).fill(Color.razerGreenBright.opacity(0.20))
                    Image(systemName: "chart.bar.fill")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(Color.razerGreenBright)
                }
                .frame(width: 56, height: 56)
                VStack(alignment: .leading, spacing: 3) {
                    Text("帮助改进 MacBasilisk V3X？").font(.system(size: 20, weight: .semibold))
                    Text("分享基本信息，帮助开发者决定优先适配哪些鼠标。")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            titledSection("本机会发送以下内容") {
                UsageStatsSummary(ping: stats.preview)
                sectionNote("本机标识经过混淆处理，重装后保持不变，"
                    + "可避免重复计数，无法还原为序列号。")
            }
            titledSection("不会发送的内容") {
                sectionNote("姓名、邮箱、IP 地址、文件，以及点击、输入和应用设置。")
            }
            sectionNote("安装、每次更新以及连接尚未上报的鼠标时"
                + "各发送一次。你可以随时在设置中关闭共享"
                + "或删除已保存的数据。")
            HStack(spacing: 10) {
                Link("隐私详情", destination: ProjectLinks.privacy)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.razerGreenText)
                Spacer()
                Button("不用了") { stats.setConsent(false); onDone() }
                    .keyboardShortcut(.cancelAction)
                // Not the default action: Return shouldn't be a way to say yes without reading.
                Button("共享") { stats.setConsent(true); onDone() }
                    .buttonStyle(RazerProminentButtonStyle())
            }
        }
        .padding(22)
        .frame(width: 440)
    }
}

/// The ping in words: one row per thing sent. Shared by the consent window and the card.
struct UsageStatsSummary: View {
    let ping: UsagePing

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            row("鼠标", ping.mice.isEmpty ? "尚未连接" : ping.mice.map(\.name).joined(separator: ", "))
            row("MacBasilisk V3X", ping.app)
            row("macOS", "\(ping.os), \(ping.arch == "arm64" ? "Apple Silicon" : "Intel")")
            row("本机标识", "\(ping.id.prefix(8))…\(ping.id.suffix(4))", mono: true)
        }
    }

    private func row(_ label: String, _ value: String, mono: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label).font(.system(size: 12.5))
            Spacer(minLength: 12)
            Text(value)
                .font(mono ? .system(size: 11.5, design: .monospaced) : .system(size: 12.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }
}

/// The JSON a ping goes as, for "What's sent". The same value the app posts.
struct UsageStatsJSON: View {
    let ping: UsagePing

    var body: some View {
        Text(ping.json(pretty: true))
            .font(.system(size: 10.5, design: .monospaced))
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(Color.black.opacity(0.25), in: RoundedRectangle(cornerRadius: 8))
    }
}

/// The question, for someone who already had MacRazer: a card in the Updated window, which
/// they see anyway, rather than a second window on top of it. Stays after an answer to say
/// what happens next.
struct UsageStatsCard: View {
    @ObservedObject var stats: UsageStats
    @State private var answered = false
    @State private var showDetails = false

    var body: some View {
        if stats.isAsking && stats.consent == .undecided || answered {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "chart.bar.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.razerGreenBright)
                    Text("帮助改进 MacBasilisk V3X？").font(.system(size: 13, weight: .semibold))
                }
                if answered {
                    sectionNote(stats.consent == .granted
                        ? "谢谢！可在“设置 › 隐私”中关闭共享或删除数据。"
                        : "不会发送使用统计。可在“设置 › 隐私”中更改。")
                } else {
                    sectionNote("共享雷蛇鼠标型号、应用版本、macOS 版本和经过混淆的本机标识，"
                        + "以免重复计数。不含个人信息，可在设置中关闭。")
                    if showDetails {
                        UsageStatsSummary(ping: stats.preview)
                    }
                    HStack(spacing: 10) {
                        Button(showDetails ? "隐藏详情" : "查看发送内容") { showDetails.toggle() }
                            .buttonStyle(.plain)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(Color.razerGreenText)
                        Spacer()
                        Button("不用了") { answer(false) }.controlSize(.small)
                        Button("共享") { answer(true) }
                            .controlSize(.small)
                            .buttonStyle(RazerProminentButtonStyle())
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.razerGreen.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.razerGreen.opacity(0.35)))
        }
    }

    private func answer(_ granted: Bool) {
        stats.setConsent(granted)
        answered = true
    }
}

/// Hosts `UsageStatsConsentView` in its own window, opened by the app, not by a click.
/// Closing it without answering isn't an answer: it's asked again later, and taken as a no
/// only the second time (`UsageStats.dismissUnanswered`).
@MainActor
final class UsageStatsWindowController: NSObject, AppWindowPresenter, NSWindowDelegate {
    private let stats: UsageStats
    /// Called a turn after the window closes, once it no longer counts as open.
    private let onClosed: () -> Void
    private var window: NSWindow?

    init(stats: UsageStats, onClosed: @escaping () -> Void) {
        self.stats = stats
        self.onClosed = onClosed
    }

    var isVisible: Bool { window?.isVisible ?? false }

    func show() { show(activating: true) }

    /// - Parameter activating: whether to take focus. False when the app opens it on its own:
    ///   someone typing elsewhere could otherwise press Esc into it and decline unread. It
    ///   still comes to the front, where it will be seen.
    func show(activating: Bool) {
        stats.beginAsking()
        if window == nil {
            let controller = WindowHostingController(rootView: UsageStatsConsentView(
                stats: stats, onDone: { [weak self] in self?.window?.close() }))
            controller.sizingOptions = [.preferredContentSize]
            let w = NSWindow(contentViewController: controller)
            w.title = "帮助改进 MacBasilisk V3X"
            w.styleMask = [.titled, .closable]
            w.isReleasedWhenClosed = false
            AppearanceSettings.shared.track(w)
            w.delegate = self
            w.center()
            window = w
        }
        if activating {
            NSApp.activate(ignoringOtherApps: true)
            window?.makeKeyAndOrderFront(nil)
        } else {
            window?.orderFrontRegardless()
        }
    }

    func windowWillClose(_ notification: Notification) {
        stats.endAsking()
        // Deferred like the Updated window's: it still counts as visible during this call.
        DispatchQueue.main.async { [weak self] in self?.onClosed() }
    }
}
