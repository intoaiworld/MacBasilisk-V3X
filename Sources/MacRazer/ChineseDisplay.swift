// SPDX-License-Identifier: GPL-2.0-or-later
// Modified for MacBasilisk V3X by liuru96 on 2026-12-22.
import Foundation

// Keep names used for shortcuts, saved profiles and gesture matching unchanged.
enum ChineseDisplay {
    private static let labels: [String: String] = [
        "Mission Control and Spaces follow the pointer": "调度中心和桌面跟随指针",
        "Reconnecting…": "正在重新连接…",
        "Connected": "已连接",
        "Connected · untested": "已连接 · 未经测试",
        "Connected · limited support": "已连接 · 部分支持",
        "On Bluetooth": "蓝牙连接",
        "In use by another app": "被其他应用占用",
        "Offline": "离线",
        "Connect a Razer mouse": "请连接雷蛇鼠标",
        "remap them yet.": "暂时无法重新映射。",
        "each while its trackpad gesture is on. ": "会跟随指针移动。",
        "down, left or right. ": "向上、下、左或右移动鼠标。",
        "is chosen. ": "恢复正常。",
        "None": "无",
        "Double Click": "双击",
        "DPI Cycle": "循环切换 DPI",
        "Gesture": "手势",
        "Click": "单击",
        "Hold": "长按",
        "Swipe Up": "上滑",
        "Swipe Down": "下滑",
        "Swipe Left": "左滑",
        "Swipe Right": "右滑",
        "Apps": "应用",
        "Launchpad": "启动台",
        "Copy  ⌘C": "复制  ⌘C",
        "Paste  ⌘V": "粘贴  ⌘V",
        "Cut  ⌘X": "剪切  ⌘X",
        "Undo  ⌘Z": "撤销  ⌘Z",
        "Redo  ⇧⌘Z": "重做  ⇧⌘Z",
        "Select All  ⌘A": "全选  ⌘A",
        "Save  ⌘S": "保存  ⌘S",
        "Find  ⌘F": "查找  ⌘F",
        "New Tab  ⌘T": "新建标签页  ⌘T",
        "Close  ⌘W": "关闭  ⌘W",
        "Back  ⌘[": "后退  ⌘[",
        "Forward  ⌘]": "前进  ⌘]",
        "Mission Control  ⌃↑": "调度中心  ⌃↑",
        "App Exposé  ⌃↓": "应用窗口  ⌃↓",
        "Space Left  ⌃←": "左侧桌面  ⌃←",
        "Space Right  ⌃→": "右侧桌面  ⌃→",
        "Screenshot  ⇧⌘4": "截屏  ⇧⌘4",
        "Switch App  ⌘Tab": "切换应用  ⌘Tab",
        "Play / Pause": "播放 / 暂停",
        "Next Track": "下一首",
        "Previous Track": "上一首",
        "Volume Up": "增大音量",
        "Volume Down": "减小音量",
        "Mute": "静音",
        "Middle Click": "中键单击",
        "Back Button": "后退键",
        "Forward Button": "前进键",
        "DPI Button": "DPI 键",
        "Wheel Click": "滚轮中键",
        "Back (4)": "后退（4）",
        "Forward (5)": "前进（5）",
        "A short press does Click. ": "短按即可单击。",
        "DPI Cycle (default)": "循环切换 DPI（默认）",
        "Left Click": "左键单击",
        "Right Click": "右键单击",
        "Back": "后退",
        "Forward": "前进",
        "Scroll Up": "向上滚动",
        "Scroll Down": "向下滚动",
    ]

    static func label(_ text: String) -> String {
        if let translated = labels[text] { return translated }
        for prefix in ["Button ", "Shortcut "] where text.hasPrefix(prefix) {
            return (prefix == "Button " ? "按键 " : "快捷键 ") + text.dropFirst(prefix.count)
        }
        if text.hasSuffix(" (MacRazer)") { return label(String(text.dropLast(11))) + " (MacRazer)" }
        return text
    }

    static func duration(_ text: String) -> String {
        text.replacingOccurrences(of: "~", with: "预计剩余 ")
            .replacingOccurrences(of: " left (est.)", with: "")
            .replacingOccurrences(of: " left", with: "")
            .replacingOccurrences(of: "d", with: "天")
            .replacingOccurrences(of: "h", with: "小时")
            .replacingOccurrences(of: "m", with: "分钟")
    }

    static func help(_ text: String) -> String {
        var result = text
        result = result.replacingOccurrences(of: "enabled. They reserve F20 while active; select DPI Cycle (default) to restore the original button.", with: "启用时会占用 F20，选择默认的 DPI 循环切换即可恢复。")
        result = result.replacingOccurrences(of: "Mission Control and the Spaces follow the pointer while you hold it, and so does App Exposé, ", with: "启用对应的触控板手势后，按住时调度中心、桌面和应用窗口")
        result = result.replacingOccurrences(of: "press is let go, or about a second into a hold, so nothing can start the instant you press ", with: "或长按约一秒后上报 DPI 按键，无法立即响应。")
        result = result.replacingOccurrences(of: "Media, Double Click, Launchpad, Gesture and keys the mouse can't type itself need MacRazer ", with: "媒体控制、双击、启动台、手势及鼠标无法直接输入的按键需要应用保持运行，")
        result = result.replacingOccurrences(of: "Media and Double Click require MacRazer running with Accessibility and Input Monitoring ", with: "媒体控制和双击需要应用保持运行并启用辅助功能和输入监控。")
        result = result.replacingOccurrences(of: "On a cable the mouse keeps only its own DPI Cycle, so every other choice needs MacRazer ", with: "有线模式仅保留 DPI 循环切换，其他功能需要应用保持运行，")
        result = result.replacingOccurrences(of: "button while it runs. It goes back to normal when MacRazer quits or DPI Cycle (default) ", with: "退出应用或选择默认的 DPI 循环切换后")
        result = result.replacingOccurrences(of: "Hold the DPI button until the gesture starts (about a second), then move the mouse up, ", with: "按住 DPI 键约一秒，等手势启动后")
        result = result.replacingOccurrences(of: "While one is set, the mouse is switched to a mode where MacRazer handles the DPI ", with: "设置后，应用将在运行时接管 DPI 按键。")
        result = result.replacingOccurrences(of: "buttons. macOS can't tell those keys from your keyboard's, so MacRazer can't ", with: "macOS 无法区分这些按键和键盘输入，")
        result = result.replacingOccurrences(of: "it. For a gesture that starts at once, use a side button or the wheel click.", with: "需要立即触发手势时，请使用侧键或滚轮中键。")
        result = result.replacingOccurrences(of: "The numbered side buttons type number keys (1, 2, 3 and on), not mouse ", with: "带数字的侧键会输入数字（1、2、3 等）。")
        result = result.replacingOccurrences(of: "Hold the button and move the mouse up, down, left or right. ", with: "按住按键并向上、下、左或右移动鼠标。")
        result = result.replacingOccurrences(of: "Holding it without moving does Hold when you let go. ", with: "长按不移动，松开后触发长按操作。")
        result = result.replacingOccurrences(of: "running, with Accessibility and Input Monitoring on. ", with: "并启用辅助功能和输入监控。")
        result = result.replacingOccurrences(of: "This mouse only reports its DPI button when a short ", with: "此鼠标仅在短按松开时")
        result = result.replacingOccurrences(of: "Press and release it without moving to click.", with: "不移动直接松开即可单击。")
        result = result.replacingOccurrences(of: "Mission Control and Spaces follow the pointer", with: "调度中心和桌面跟随指针")
        result = result.replacingOccurrences(of: "each while its trackpad gesture is on. ", with: "会跟随指针移动。")
        result = result.replacingOccurrences(of: "A short press does Click. ", with: "短按即可单击。")
        result = result.replacingOccurrences(of: "down, left or right. ", with: "向上、下、左或右移动鼠标。")
        result = result.replacingOccurrences(of: "remap them yet.", with: "暂时无法重新映射。")
        result = result.replacingOccurrences(of: "is chosen. ", with: "恢复正常。")
        return result
    }
}
