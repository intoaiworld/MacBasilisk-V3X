// SPDX-License-Identifier: GPL-2.0-or-later
// Modified for MacBasilisk V3X by liuru96 on 2026-12-22.
// Part of MacRazer, a control app for Razer mice on macOS. See LICENSE and NOTICE.md.

import SwiftUI

/// The lighting test for a keyboard or mousepad: what it does, the test itself with its two
/// questions, then the review and Send. See `AccessoryTestModel`.
struct AccessoryTestView: View {
    @ObservedObject var model: AccessoryTestModel
    var onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .frame(minHeight: 260, alignment: .topLeading)
            Divider().padding(.vertical, 12)
            footer
        }
        .padding(20)
        .frame(width: 440)
    }

    @ViewBuilder private var content: some View {
        switch model.stage {
        case .intro: intro
        case .lighting: lighting
        case .review:
            if model.sendState == .sent, let report = model.finalReport(), let verdict = report.verdict {
                sent(report, verdict)
            } else {
                review
            }
        }
    }

    // MARK: Screens

    private var intro: some View {
        VStack(alignment: .leading, spacing: 10) {
            reportTitle("Test this \(model.noun)'s lighting")
            reportNote("MacBasilisk V3X sets the lighting on your \(model.deviceName) with commands borrowed from a similar model. Nobody has tried them on this one yet. This short test checks they work, and sends us the result if you like.")
            card {
                VStack(alignment: .leading, spacing: 6) {
                    Text("测试内容").font(.system(size: 12, weight: .medium))
                    Text(model.canShowRed
                         ? "Its lights go dark for three seconds, then turn red for three seconds. If they are off, they come on first. Then they go back to your brightness and to the lighting you set in MacRazer. You say what you saw."
                         : "Its lights go dark for three seconds, then come back to your brightness. If they are off, they come on first. You say what you saw.")
                        .font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
                }
            }
            if !model.canShowRed {
                reportNote("Pick an effect for it in MacBasilisk V3X first and the test can check colours too. Without one there's nothing to put back afterwards.")
            }
            if model.accessory?.canWrite == false {
                reportWarning("Razer Synapse has this \(model.noun)'s colours. Turn on Use MacBasilisk V3X on its card to run the test.")
            } else if model.accessory?.synapseRunning == true {
                reportWarning("Razer Synapse is running and may change the lights during the test. Quitting it first gives a clearer result.")
            }
            reportNote("Nothing leaves your Mac until you choose to send it.")
        }
    }

    @ViewBuilder private var lighting: some View {
        VStack(alignment: .leading, spacing: 10) {
            reportTitle("灯光")
            if model.running {
                reportRunning(model.canShowRed ? "Watch your \(model.noun): dark, then red…" : "Watch your \(model.noun): dark for a moment…")
            } else if let record = model.report?.lighting {
                if let data = record.data, data.anyShown {
                    if data.dimShown { reportQuestion("Did the lights go dark for a moment?", $model.dimmed) }
                    if data.redShown {
                        reportQuestion(data.dimShown ? "Then did they turn red?" : "Did the lights turn red for a moment?",
                                       $model.turnedRed)
                    }
                    reportNote(data.restored
                               ? "Everything has been put back."
                               : "Something couldn't be put back. Check its lighting in the popover.")
                } else if model.unreachable {
                    reportWarning("MacBasilisk V3X lost touch with your \(model.noun) before the test could start. Check it's plugged in, close this window and try again.")
                } else {
                    reportWarning("Your \(model.noun) didn't take the lighting commands, so there was nothing to watch. Send the report anyway: it shows us which commands it refused.")
                }
            }
        }
    }

    private var review: some View {
        let report = model.finalReport()
        return VStack(alignment: .leading, spacing: 10) {
            reportTitle("查看报告")
            reportNote(model.canSend
                ? "Send emails this report to the maintainer. You can also copy it, or open a GitHub issue and paste it in."
                : "Copy the report, or open a GitHub issue and paste it in.")
            if let report, let verdict = report.verdict {
                card {
                    VStack(spacing: 4) {
                        reportRow(report.device.name, String(format: "0x%04X", report.device.productID)
                            + (report.identify.data?.firmware.map { ", \($0)" } ?? ""))
                        if !verdict.passed.isEmpty { reportRow("有效", verdict.passed.joined(separator: ", "), color: .razerGreenText) }
                        if !verdict.failed.isEmpty { reportRow("无效", verdict.failed.joined(separator: ", "), color: .batteryMid) }
                        if !verdict.skipped.isEmpty { reportRow("不确定", verdict.skipped.joined(separator: ", ")) }
                    }
                }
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
            TextField("姓名或 GitHub 用户名（可选）", text: $model.credit)
                .inputBox()
            if model.canSend {
                VStack(alignment: .leading, spacing: 6) {
                    TextField("如需回复，请填写邮箱（可选）", text: $model.replyEmail)
                        .inputBox()
                    if let problem = model.emailProblem {
                        reportWarning(problem)
                    } else {
                        Text("仅点击“发送”时附上姓名和邮箱，仅维护者可见。")
                            .font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                }
            }
            TextEditor(text: Binding(get: { model.comment },
                                     set: { model.comment = String($0.prefix(DeviceReportOutput.maxComment)) }))
                .editorBox(placeholder: "意见或反馈（可选）", isEmpty: model.comment.isEmpty)
            if model.copied { reportNote("已复制。") }
            if model.issueOpened { reportNote("The full report is on your clipboard. Paste it into the issue before you submit it.") }
            switch model.sendState {
            case .sending: reportRunning("正在发送…")
            case .failed(let outcome):
                reportSendFailure(DeviceTestView.sendFailure(outcome), mail: ProjectLinks.mail(
                    subject: "MacRazer device report" + (report.map { ": \($0.device.name)" } ?? "")))
            case .idle, .sent: EmptyView()
            }
        }
    }

    private func sent(_ report: DeviceReport, _ verdict: DeviceTestVerdict) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            reportTitle("感谢反馈")
            card {
                Text(AccessoryTestModel.thankYou(verdict, noun: model.noun))
                    .font(.system(size: 13)).fixedSize(horizontal: false, vertical: true)
            }
            reportNote(report.replyEmail.map { "Your report is on its way to the maintainer, who can reply to \($0)." }
                       ?? "Your report is on its way to the maintainer.")
        }
    }

    // MARK: Footer

    @ViewBuilder private var footer: some View {
        HStack {
            switch model.stage {
            case .intro:
                Button("取消", action: onClose)
                Spacer()
                Button("开始") { model.start() }
                    .keyboardShortcut(.defaultAction).buttonStyle(RazerProminentButtonStyle())
                    .disabled(model.running || model.accessory?.isOpen != true || model.accessory?.canWrite != true)
            case .lighting:
                Button("取消", action: onClose).disabled(model.running)
                Spacer()
                Button("下一步") { model.next() }
                    .keyboardShortcut(.defaultAction).buttonStyle(RazerProminentButtonStyle())
                    .disabled(model.running || !model.answered)
            case .review where model.sendState == .sent:
                Spacer()
                Button("完成", action: onClose).keyboardShortcut(.defaultAction).buttonStyle(RazerProminentButtonStyle())
            case .review:
                Button("返回") { model.back() }
                Button("复制") { model.copyReport() }
                Button("在 GitHub 提交问题") { model.openGitHubIssue() }
                Spacer()
                // No default shortcut, as in the mouse test: Return in a field would send early.
                if model.canSend {
                    Button("发送") { model.send() }
                        .buttonStyle(RazerProminentButtonStyle())
                        .disabled(model.sendState == .sending || model.emailProblem != nil)
                } else {
                    Button("完成", action: onClose)
                }
            }
        }
        .controlSize(.large)
    }

}
