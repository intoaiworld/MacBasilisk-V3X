// SPDX-License-Identifier: GPL-2.0-or-later
// Modified for MacBasilisk V3X by liuru96 on 2026-12-22.
// Part of MacRazer, a control app for Razer mice on macOS. See LICENSE and NOTICE.md.

import SwiftUI

/// First-run setup / permissions screen. Explains the two macOS permissions MacRazer needs,
/// shows their live status, and grants them with the native prompts. Reachable any time from
/// the menu bar's "Setup & Permissions…".
struct PermissionsView: View {
    @ObservedObject var model: PermissionsModel
    @ObservedObject var controller: MouseController
    var onDone: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            permissionRow(
                title: "输入监控",
                why: "允许 MacBasilisk V3X 与鼠标通信，读取电量并调节 DPI、回报率和灯光。",
                granted: model.inputMonitoring,
                required: true,
                grant: { model.grantInputMonitoring() },
                openSettings: { model.openInputMonitoringSettings() }
            )
            permissionRow(
                title: "辅助功能",
                why: "用于按键映射和反转滚动方向。不使用这两项功能可跳过。",
                granted: model.accessibility,
                required: false,
                grant: { model.grantAccessibility() },
                openSettings: { model.openAccessibilitySettings() }
            )
            if model.needsRelaunch { relaunchBanner }
            statusLine
            if !model.inputMonitoring { relaunchTip }
            footer
        }
        .padding(22)
        .frame(width: 420)
        .onAppear { model.recheck() }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 11).fill(Color.razerGreenBright.opacity(0.20))
                Image(nsImage: MenuBarIcon.mouse(pointSize: 24, razerCutout: true))
                    .renderingMode(.template).resizable().scaledToFit()
                    .frame(width: 24, height: 24)
                    .foregroundStyle(Color.razerGreenBright)
            }
            .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text("设置 MacBasilisk V3X").font(.system(size: 17, weight: .semibold))
                Text("请授予以下 macOS 权限。")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            }
            Spacer()
        }
    }

    // MARK: Permission row

    private func permissionRow(
        title: String, why: String, granted: Bool, required: Bool,
        grant: @escaping () -> Void, openSettings: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(title).font(.system(size: 13, weight: .semibold))
                if !required {
                    Text("可选")
                        .font(.system(size: 10, weight: .medium))
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Color.primary.opacity(0.10), in: Capsule())
                        .foregroundStyle(.secondary)
                }
                Spacer()
                statusPill(granted: granted)
            }
            Text(why)
                .font(.system(size: 11)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if !granted {
                HStack(spacing: 10) {
                    Button(action: grant) {
                        Text("授权…").font(.system(size: 12, weight: .medium))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(RazerProminentButtonStyle())
                    Button("打开设置", action: openSettings)
                        .buttonStyle(.bordered)
                        .font(.system(size: 12))
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(granted ? Color.batteryFull.opacity(0.45) : Color.clear, lineWidth: 1)
        )
    }

    private func statusPill(granted: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: granted ? "checkmark.circle.fill" : "exclamationmark.circle")
                .font(.system(size: 11, weight: .semibold))
            Text(granted ? "已授权" : "待授权").font(.system(size: 11, weight: .medium))
        }
        .foregroundStyle(granted ? Color.batteryFull : Color.batteryMid)
    }

    // MARK: Relaunch

    private var relaunchBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "arrow.triangle.2.circlepath")
                .foregroundStyle(Color.batteryMid)
            VStack(alignment: .leading, spacing: 2) {
                Text("重新启动以完成设置").font(.system(size: 12, weight: .semibold))
                Text("已启用输入监控，重启 MacBasilisk V3X 后生效。")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 4) {
                Button("重新启动") { model.relaunch() }
                    .buttonStyle(RazerProminentButtonStyle())
                    .font(.system(size: 12, weight: .medium))
                if model.relaunchFailed {
                    Text("重启失败，请手动退出并重新打开 MacBasilisk V3X。")
                        .font(.system(size: 10)).foregroundStyle(Color.batteryLow)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.batteryMid.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: Device-detected confirmation

    @ViewBuilder private var statusLine: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(controller.connected ? Color.batteryFull : Color.secondary)
                .frame(width: 8, height: 8)
            if controller.connected, let name = controller.deviceName {
                Text(verbatim: "\(name) 已连接").font(.system(size: 11, weight: .medium))
            } else if model.inputMonitoring {
                Text("尚未检测到雷蛇鼠标。请插入 2.4 GHz 接收器或连接 USB-C 线。"
                     + "仅以下型号支持蓝牙：\(RazerDevices.bluetoothModelNames.joined(separator: ", "))。")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("请允许输入监控以检测鼠标。")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 4)
    }

    /// Explains the macOS gotcha: enabling the permission in System Settings while the app is
    /// already running has no effect until relaunch (the process caches its TCC decision).
    private var relaunchTip: some View {
        Text("在系统设置里已打开，仍显示“待授权”？"
             + "输入监控需要重启应用才能生效，请点击下方的“退出并重启”。")
            .font(.system(size: 10)).foregroundStyle(.tertiary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4)
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 10) {
            RerunButton("重新检查", compact: true) { model.recheck() }
            if !model.inputMonitoring {
                Button("退出并重启") { model.relaunch() }
                    .buttonStyle(.bordered).font(.system(size: 12))
                    .help("重新启动应用以使输入监控权限生效。")
                if model.relaunchFailed {
                    Text("重启失败，请手动退出并重新打开 MacBasilisk V3X。")
                        .font(.system(size: 10)).foregroundStyle(Color.batteryLow)
                }
            }
            Spacer()
            // Green once there's nothing left to do; until then a plain button like its neighbour.
            if model.allRequiredGranted {
                Button("完成") { onDone?() }
                    .buttonStyle(RazerProminentButtonStyle())
                    .font(.system(size: 12, weight: .medium))
            } else {
                Button("关闭") { onDone?() }
                    .buttonStyle(.bordered)
                    .font(.system(size: 12, weight: .medium))
            }
        }
    }
}
