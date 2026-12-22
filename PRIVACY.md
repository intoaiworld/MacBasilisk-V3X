# 隐私与权限 · Privacy and permissions

- 蓝牙连接需要蓝牙权限。部分接收器功能可能需要输入监控。全局按键映射需要辅助功能权限，部分 macOS 版本将它列在「系统与 App 保护覆盖」中。这项权限可能允许控制其他应用和访问敏感内容。只向你信任的构建授权，不用改键时可在系统设置的隐私与安全中撤销。
- 映射在应用运行时生效，可能同时影响其他鼠标的对应按键。设置、电量历史和可选调试日志保留在本机。公开版本使用独立标识 `io.github.liuru96.macbasilisk-v3x`。
- 应用会联网向 GitHub 查询本仓库的发布版本，GitHub 可收到 IP 地址等常规请求信息。标准打包脚本不配置上游统计、报告或排行榜服务，默认手动确认安装。可选择自动安装同签名更新。应用内更新前在本机备份偏好设置和自定义图片。手动打开外部链接时适用相应网站的隐私政策。
- GitHub Issues 公开可见。提交前请移除姓名、路径、设备序列号、蓝牙地址、凭据和其他隐私信息。不要公开完整的系统诊断文件。

## English

Bluetooth and some receiver functions may require Bluetooth or Input Monitoring access. Global remapping requires Accessibility access, which may grant broad control over your Mac. Only authorize trusted builds. Revoke access in Privacy & Security when no longer needed. Mappings may affect other pointing devices.

Preferences, battery history and optional diagnostic logs are stored locally. Release checks contact GitHub for this fork and expose normal network metadata including your IP address. Standard packaged builds do not configure upstream analytics, reporting or leaderboard services. Automatic installation is opt-in. Preferences and custom images are backed up locally before in-app updates. External links are subject to each site's policies. GitHub issues are public. Redact identifiers, credentials, paths and other personal data before submitting.

启用侧键录屏后，单击会调用系统工具录制主屏幕可见内容，可能包含私人信息。视频无声，保存在本机「影片」目录，不上传。可点菜单栏停止，或在系统设置中撤销屏幕录制权限。系统工具栏单独发起的录制使用其自身设置。
