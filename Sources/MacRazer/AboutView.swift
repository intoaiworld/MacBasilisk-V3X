// SPDX-License-Identifier: GPL-2.0-or-later
// Modified for MacBasilisk V3X by liuru96 on 2026-12-22.
// Part of MacRazer, a control app for Razer mice on macOS. See LICENSE and NOTICE.md.

import SwiftUI

/// About MacRazer.
///
/// More than a version number, because this app has things it genuinely owes the people
/// reading it: it uses Razer's trademarks descriptively and must say it isn't Razer's, and its
/// mouse protocol was ported from OpenRazer — which is why the project is GPL at all, and why
/// their credit belongs somewhere a user can actually see rather than only in `NOTICE.md`.
struct AboutView: View {
    /// Not optional: a defaulted no-op would let a caller ship a Done button that depresses
    /// and does nothing, with no compiler error.
    var onDone: () -> Void

    /// Notes for the version this is the About box of, when the app has them. The popover's
    /// "Updated to …" card is shown once and then dismissed; this is where they stay
    /// findable afterwards, next to the version number they belong to.
    var notes: [VersionedNotes] = []

    @State private var showingNotes = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            unofficialSection
            openRazerSection
            licenseSection
            hiveshipSection
            footer
        }
        .padding(22)
        .frame(width: 460)
        // Content that cannot be empty, rather than an `if let` inside the builder: the row
        // that sets `showingNotes` is gated on the same notes, but the two gates sit far apart
        // and a sheet with an empty body is a blank panel with no way out but Escape.
        .sheet(isPresented: $showingNotes) {
            WhatsNewPage(version: AppInfo.displayVersion,
                         releases: notes,
                         canInstallInPlace: false,
                         onBack: { showingNotes = false },
                         onUpdate: nil) // already running it
                .frame(width: 380, height: 460)
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 13).fill(Color.razerGreenBright.opacity(0.20))
                Image(nsImage: MenuBarIcon.mouse(pointSize: 32, razerCutout: true))
                    .renderingMode(.template).resizable().scaledToFit()
                    .frame(width: 32, height: 32)
                    .foregroundStyle(Color.razerGreenBright)
            }
            .frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 3) {
                Text("MacBasilisk V3X").font(.system(size: 22, weight: .semibold))
                Text("版本 \(AppInfo.displayVersion)（构建号 \(AppInfo.displayBuild)）")
                    .font(.system(size: 12)).foregroundStyle(.secondary).monospacedDigit()
                HStack(spacing: 4) {
                    Text("定制版 intoaiworld · 原作者").font(.system(size: 12)).foregroundStyle(.secondary)
                    Link("SorcRR", destination: ProjectLinks.developer)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.razerGreenText)
                }
                whatsNewRow
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: Sections

    private var unofficialSection: some View {
        titledSection("非官方") {
            sectionNote("独立社区项目，与雷蛇公司无隶属关系，"
                        + "未经其授权或背书。")
            // "Used here only to describe compatibility" is the conventional descriptive-use
            // wording and the reason this app may put Razer's marks on screen at all, so it
            // stays as written. Only the semicolon became a full stop.
            sectionNote("“Razer”“Cobra”“HyperSpeed”“Synapse”和“Chroma”均为"
                        + "雷蛇公司的商标，仅用于说明兼容性。"
                        + "本应用使用原创鼠标图标，不使用雷蛇标志。")
        }
    }

    private var openRazerSection: some View {
        titledSection("基于 OpenRazer") {
            sectionNote("鼠标通信功能移植自 OpenRazer 的 Linux 驱动，"
                        + "包括命令字节、报告结构、CRC 和 Cobra 指令集。"
                        + "感谢他们完成了底层逆向工程。")
            sectionNote("Cobra HyperSpeed 适配参考了 dyharlan 提交、z3ntu 审核的"
                        + "第 2583 号改动，该改动确认此鼠标沿用 Cobra Pro 协议。")
            HStack(spacing: 14) {
                Link("OpenRazer", destination: ProjectLinks.openRazer)
                Link("PR #2583", destination: ProjectLinks.cobraHyperSpeedPR)
            }
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(Color.razerGreenText)
        }
    }

    private var licenseSection: some View {
        titledSection("许可证") {
            sectionNote("采用 GPL-2.0 或更高版本，"
                        + "因为本应用基于采用 GPL 的 OpenRazer。")
            sectionNote("本软件按原样提供，不作任何担保。通过 HID 与鼠标通信，"
                        + "仅发送与 OpenRazer 和 Synapse 相同的功能报告，"
                        + "使用风险由用户承担。")
            Link("查看定制版源码", destination: ProjectLinks.repo)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(Color.razerGreenText)
        }
    }

    // MARK: What's new

    /// Sits under the version because that is the question it answers. Shown only when the
    /// app actually has the notes for the version running — a row that opened an empty page
    /// would be worse than no row.
    @ViewBuilder
    private var whatsNewRow: some View {
        if !notes.isEmpty {
            Button { showingNotes = true } label: {
                HStack(spacing: 4) {
                    Text("\(AppInfo.displayVersion) 更新内容")
                    Image(systemName: "chevron.right").font(.system(size: 8, weight: .semibold))
                }
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(Color.razerGreenText)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: For developers

    /// The one piece of this window that is not about MacRazer.
    ///
    /// It describes what Hiveship is and stops there. It does not say MacRazer's own work is
    /// planned or tracked in it — that board is not public, so a reader who clicked on the
    /// strength of "tracked here" would land on a signup page instead of the thing they were
    /// promised. Saying what the product does and offering a button asks for the same click
    /// without setting up that gap.
    ///
    /// In About rather than the popover: the popover is opened daily to read a battery
    /// percentage, and nothing permanent there stays subtle past the third time you see it.
    private var hiveshipSection: some View {
        titledSection("开发者信息") {
            sectionNote("MacBasilisk V3X 使用 Hiveship 管理开发工作。"
                        + "它可用于规划任务、跟踪问题，并将任务分配给"
                        + "编程助手或团队成员。")
            Link(destination: ElsewhereLinks.hiveship) {
                Label("访问 Hiveship", systemImage: "arrow.up.right")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
    }

    // MARK: Footer

    /// Issues rather than an email address: reports land somewhere they can be tracked, and
    /// there is no address in a public binary for scrapers to harvest.
    private var footer: some View {
        HStack(spacing: 10) {
            Link(destination: ProjectLinks.issues) {
                Label("反馈问题", systemImage: "exclamationmark.bubble")
            }
            .buttonStyle(.bordered)
            Link(destination: ProjectLinks.tip) {
                Label("赞赏原作者 SorcRR", systemImage: "heart")
            }
            .buttonStyle(.bordered)
            .tint(.razerGreenText)
            Spacer(minLength: 0)
            Button("完成") { onDone() }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(RazerProminentButtonStyle())
        }
        .controlSize(.small)
        .font(.system(size: 11.5))
    }
}
