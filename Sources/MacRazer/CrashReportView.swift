// SPDX-License-Identifier: GPL-2.0-or-later
// Modified for MacBasilisk V3X by liuru96 on 2026-12-22.
// Part of MacRazer, a control app for Razer mice on macOS. See LICENSE and NOTICE.md.

import SwiftUI

/// Shown on the launch after a crash: what happened, exactly what would be sent, and the
/// choice. Sending goes to the maintainer alone, so unlike the device test's GitHub issue it
/// can carry a reply email.
struct CrashReportView: View {
    @ObservedObject var model: CrashReportModel
    var onDone: () -> Void
    var onDontAskAgain: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            Divider()
            if model.state == .sent {
                Text("感谢反馈，报告已发送。")
                    .font(.system(size: 12.5)).fixedSize(horizontal: false, vertical: true)
            } else {
                summary
                fields
            }
            footer
        }
        .padding(22)
        .frame(width: 440)
    }

    private var header: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 13).fill(Color.batteryMid.opacity(0.20))
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(Color.batteryMid)
            }
            .frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 3) {
                Text("MacBasilisk V3X 意外退出").font(.system(size: 20, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 12)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    private var subtitle: String {
        let ask = "发送崩溃报告有助于修复问题。"
        return model.count > 1 ? "已意外退出 \(model.count) 次，这是最近一次的报告。\(ask)" : ask
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            row("版本", "\(model.report.appVersion) (\(model.report.build))")
            row("macOS", model.report.os)
            if let exception = model.report.exception { row("问题", exception) }
            if let place = model.whereItCrashed { row("位置", place) }
            ClickableDisclosure("查看完整发送内容") {
                ScrollView {
                    Text(CrashReportOutput.json(model.finalReport()))
                        .font(.system(size: 10, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: 130)
            }
            .font(.system(size: 11))
            note("不包含账户名或可识别此设备的信息。")
        }
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextEditor(text: Binding(get: { model.comment },
                                     set: { model.comment = String($0.prefix(DeviceReportOutput.maxComment)) }))
                .editorBox(placeholder: "退出前你正在做什么？（可选）", isEmpty: model.comment.isEmpty)
            TextField("如需回复，请填写邮箱（可选）", text: $model.replyEmail)
                .inputBox()
            if let problem = model.emailProblem { warning(problem) }
            if case .failed(let message) = model.state { reportSendFailure(message, mail: model.mailInstead) }
        }
    }

    private var footer: some View {
        HStack {
            if model.state != .sent {
                Button("不再询问", action: onDontAskAgain)
                    .buttonStyle(.plain).font(.system(size: 11.5)).foregroundStyle(.secondary)
            }
            Spacer()
            if model.state == .sent {
                Button("完成", action: onDone)
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(RazerProminentButtonStyle())
            } else {
                Button("不发送", action: onDone)
                    .keyboardShortcut(.cancelAction)
                Button {
                    Task { await model.send() }
                } label: {
                    if model.state == .sending {
                        // The light scheme draws the spinner dark, so it reads on the green.
                        ProgressView().controlSize(.small).environment(\.colorScheme, .light)
                    } else { Text("发送报告") }
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(RazerProminentButtonStyle())
                .disabled(!model.canSend)
            }
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).foregroundStyle(.secondary)
            Spacer(minLength: 12)
            Text(value).multilineTextAlignment(.trailing).lineLimit(2).textSelection(.enabled)
        }
        .font(.system(size: 12))
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }

    private func warning(_ text: String) -> some View {
        Text(text).font(.system(size: 12)).foregroundStyle(Color.batteryMid).fixedSize(horizontal: false, vertical: true)
    }
}
