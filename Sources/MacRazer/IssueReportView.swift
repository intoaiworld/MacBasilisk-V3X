// SPDX-License-Identifier: GPL-2.0-or-later
// Modified for MacBasilisk V3X by liuru96 on 2026-12-22.
// Part of MacRazer, a control app for Razer mice on macOS. See LICENSE and NOTICE.md.

import SwiftUI

/// "Report an Issue…": a description, an optional name and email, and Send. Laid out like
/// the device test, at its width, so the app's two report windows look like one family.
struct IssueReportView: View {
    @ObservedObject var model: IssueReportModel
    var onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if model.sendState == .sent { sent } else { form }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            Divider().padding(.vertical, 12)
            footer
        }
        .padding(20)
        .frame(width: 440)
    }

    // MARK: Form

    private var form: some View {
        VStack(alignment: .leading, spacing: 10) {
            reportTitle("遇到了什么问题？")
            reportNote(model.canSend
                 ? "点击“发送”后才会通过邮件将内容发给维护者。"
                 : "在 GitHub 上提交问题后，维护者才能看到内容。")
            inputs
                // The report was built when Send was pressed; an edit now wouldn't go with it.
                .disabled(model.sendState == .sending)
            if model.issueNeedsPaste {
                reportNote("描述已复制，请在提交前粘贴到问题中。")
            }
            switch model.sendState {
            case .sending: reportRunning("正在发送…")
            case .failed(let outcome):
                // The email starts with what they wrote, so nothing has to be typed again.
                reportSendFailure(DeviceTestView.sendFailure(outcome, emailHint: "删除个人信息后提交至 \(ProjectLinks.contactEmail)"),
                                  mail: model.mailInstead)
            case .idle, .sent: EmptyView()
            }
        }
    }

    private var inputs: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .trailing, spacing: 2) {
                TextEditor(text: Binding(get: { model.description },
                                         set: { model.description = String($0.prefix(DeviceReportOutput.maxComment)) }))
                    .editorBox(placeholder: "请描述实际情况和预期结果",
                               isEmpty: model.description.isEmpty, height: 110)
                // Verbatim: a localized number would print 2000 as "2.000" in some regions.
                Text(verbatim: "\(model.description.count) / \(DeviceReportOutput.maxComment)")
                    .font(.system(size: 10)).foregroundStyle(.secondary)
            }
            // Only Send carries the name and email, so without the Worker they'd go nowhere.
            if model.canSend {
                TextField("姓名（可选）", text: Binding(
                    get: { model.name },
                    set: { model.name = String($0.prefix(IssueReportOutput.maxName)) }))
                    .inputBox()
                VStack(alignment: .leading, spacing: 6) {
                    TextField("如需回复，请填写邮箱（可选）", text: $model.replyEmail)
                        .inputBox()
                    if let problem = model.emailProblem {
                        reportWarning(problem)
                    } else {
                        // The GitHub issue is public, so it leaves both out.
                        Text("只有点击“发送”才会附上姓名和邮箱，仅维护者可见。")
                            .font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Toggle("附上应用和鼠标信息", isOn: $model.includeDetails)
                    .toggleStyle(.checkbox).font(.system(size: 12))
                if model.includeDetails {
                    Text(IssueReportOutput.detailLines(model.details).joined(separator: "\n"))
                        .font(.system(size: 10)).foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, 20)
                }
            }
        }
    }

    // MARK: Thank you

    private var sent: some View {
        VStack(alignment: .leading, spacing: 10) {
            reportTitle("感谢反馈")
            card {
                // The address that went, not whatever the field holds now.
                Text(model.sentReplyEmail.map { "报告已发给维护者，可通过 \($0) 回复你。" }
                     ?? "报告已发给维护者。")
                    .font(.system(size: 13)).fixedSize(horizontal: false, vertical: true)
            }
            // Only once it's sent: the person has just helped, and the ask is the footer's
            // quiet button, not a banner.
            reportNote(DeviceTestView.tipLine(.full))
        }
    }

    // MARK: Footer

    @ViewBuilder private var footer: some View {
        HStack {
            if model.sendState == .sent {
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
            } else {
                Button("在 GitHub 提交问题") { model.openGitHubIssue() }
                    .disabled(!model.hasDescription)
                Spacer()
                Button("取消", action: onClose).keyboardShortcut(.cancelAction)
                // No Return shortcut: Return in the name or email field would send the report
                // before it's finished, and it can't be sent twice.
                if model.canSend {
                    Button("发送") { Task { await model.send() } }
                        .buttonStyle(RazerProminentButtonStyle())
                        .disabled(model.sendDisabled)
                }
            }
        }
        .controlSize(.large)
    }
}
