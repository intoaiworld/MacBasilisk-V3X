// SPDX-License-Identifier: GPL-2.0-or-later
import AppKit

/// Only the process started here can be stopped by the mouse.
@MainActor final class NativeRecording: NSObject {
    static let shared = NativeRecording()
    private var capture: Process?
    // Interactive toolbar, initially in Record Selected Portion. Never fall back to immediate capture.
    nonisolated static func arguments(for file: URL) -> [String] {
        ["-i", "-U", "-Jvideo", file.path]
    }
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
            process.arguments = Self.arguments(for: file)
            process.terminationHandler = { _ in
                DispatchQueue.main.async { NativeRecording.shared.finished() }
            }
            try process.run()
            capture = process
        } catch { message("无法启动录屏。请检查「影片」文件夹和屏幕录制权限。") }
    }

    func stop() {
        guard let capture, capture.isRunning, !stopping else { return }
        stopping = true
        capture.interrupt()
    }

    private func finished() {
        // Esc and closing the native picker both normally leave no file.
        capture = nil
        stopping = false
    }

    private func message(_ text: String) {
        let alert = NSAlert()
        alert.messageText = "屏幕录制"
        alert.informativeText = text
        alert.runModal()
    }
}
