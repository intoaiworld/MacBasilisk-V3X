// SPDX-License-Identifier: GPL-2.0-or-later
import AppKit

/// Only the process started here can be stopped by the mouse.
@MainActor final class NativeRecording: NSObject {
    static let shared = NativeRecording()
    private var capture: Process?
    private var indicator: NSStatusItem?
    private var stopping = false

    @objc func toggle() {
        if capture != nil { stop(); return }
        guard CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess() else {
            message("请在系统设置的「隐私与安全性」中允许 MacBasilisk V3X 录制屏幕，然后重新打开应用。")
            return
        }
        do {
            let folder = try FileManager.default.url(for: .moviesDirectory, in: .userDomainMask,
                                                     appropriateFor: nil, create: true)
            let date = DateFormatter()
            date.dateFormat = "yyyy-MM-dd HH.mm.ss.SSS"
            let file = folder.appendingPathComponent("录屏 " + date.string(from: Date()) + ".mov")
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            process.arguments = ["-v", "-D1", "-T0", file.path]
            process.terminationHandler = { _ in
                DispatchQueue.main.async { NativeRecording.shared.finished(file) }
            }
            try process.run()
            capture = process
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            item.button?.title = "🔴 停止录屏"
            item.button?.target = self
            item.button?.action = #selector(toggle)
            indicator = item
        } catch { message("无法启动录屏。请检查「影片」文件夹和屏幕录制权限。") }
    }

    func stop() {
        guard let capture, capture.isRunning, !stopping else { return }
        stopping = true
        indicator?.button?.title = "正在保存…"
        capture.interrupt()
    }

    private func finished(_ file: URL) {
        if let indicator { NSStatusBar.system.removeStatusItem(indicator) }
        indicator = nil
        capture = nil
        stopping = false
        if ((try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) == 0 {
            message("录屏未保存。请检查屏幕录制权限和可用磁盘空间。")
        }
    }

    private func message(_ text: String) {
        let alert = NSAlert()
        alert.messageText = "屏幕录制"
        alert.informativeText = text
        alert.runModal()
    }
}
