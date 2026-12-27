<!-- Modified for MacBasilisk V3X by liuru96 on 2026-12-22. -->
<img src="docs/mark.png" alt="" width="82">

# MacBasilisk V3X

[项目主页](https://intoaiworld.github.io/MacBasilisk-V3X/) · [下载 DMG](https://github.com/intoaiworld/MacBasilisk-V3X/releases/download/v1.0.0-beta.5/MacBasilisk-V3X-1.0.0-beta.5.dmg) · [v1.0.0-beta.5 发布说明](https://github.com/intoaiworld/MacBasilisk-V3X/releases/tag/v1.0.0-beta.5)

[English](README.en.md) · [隐私与权限](PRIVACY.md) · [问题反馈](https://github.com/intoaiworld/MacBasilisk-V3X/issues) · [上游 MacRazer](https://github.com/SorcRR/MacRazer)

为 **Razer Basilisk V3 X HyperSpeed** 定制的 macOS 中文菜单栏工具。查看电量、调整可用的鼠标设置，或在示意图上选择按键。无需安装 Synapse。

这是 intoaiworld 维护的独立社区分支，与 Razer 无隶属关系。公开测试版采用固定自签名，未获 Apple 公证，macOS 可能阻止打开。确认来源后打开 DMG，将应用拖入「应用程序」。界面以简体中文为主，部分诊断信息保留英文。

<p align="center"><img src=".github/screenshots/basilisk.png" width="345" alt="单栏主面板，含电池、灵敏度和灯光设置"></p>

### 连接和改键

| 功能 | 使用方式 |
| --- | --- |
| 电量与续航 | 菜单栏显示剩余电量，点击电量查看电源设置。续航是根据使用记录估算的。 |
| 灵敏度 | 可写范围取决于连接方式和设备返回的能力。蓝牙下显示「只读」时，请使用鼠标上的 DPI 键切换。 |
| 回报率与配置 | 回报率是鼠标每秒报告位置的次数。蓝牙下不能调节，配置方案也可能不可用。 |
| 按键 | 切换正面、侧面或电池仓。滚轮按下和侧键 4、5 可改键。左右键保留系统功能，扳机和电池仓标注提供说明。 |

![按键示意图及功能选择](.github/screenshots/mapping.png)

截图由应用用模拟数据生成。示意图由代码绘制，不包含产品照片。实际可用项以连接设备后显示的状态为准。

<a id="build"></a>
### 从源码运行

需要 macOS 和包含 macOS 26 SDK 的 Xcode 26 或更高版本。项目最低部署目标为 macOS 13，较旧系统使用兼容外观。未逐一验证所有系统与固件。

```sh
git clone https://github.com/intoaiworld/MacBasilisk-V3X.git
cd MacBasilisk-V3X
swift test
./Scripts/build-app.sh
open "MacBasilisk V3X.app"
```

构建脚本生成 Apple Silicon 与 Intel 通用应用。请先退出其他控制同一只鼠标的工具。公开版使用独立的应用标识和本地目录，不会自动迁移 MacRazer 或早期试用版的设置。若已安装同名应用，请先备份。

只在需要时向可信构建授予权限。全局改键需要较高的系统权限，也可能影响其他鼠标。详见[隐私与权限](PRIVACY.md)。遇到问题请提交脱敏后的复现步骤，注明系统版本、鼠标型号和连接方式。

### 来源与许可

基于 [SorcRR/MacRazer](https://github.com/SorcRR/MacRazer)，设备协议工作源自 [OpenRazer](https://github.com/openrazer/openrazer)。保留上游 [GPL v2 许可证](LICENSE)、各源文件的许可标记及[贡献声明](NOTICE.md)。[变更记录](CHANGELOG.md)包含上游历史。[参与贡献](CONTRIBUTING.md)。

仓库的 Sponsor 按钮和应用内的原作者赞赏链接均指向上游作者 SorcRR。

### 应用内更新与本机图片

从 beta.3 起，测试版可在设置中检查新版并点「立即安装」，自动安装默认关闭。安装前会核对应用标识、版本和签名证书。首次更换签名或应用标识可能要重新授权。请勿将自签名证书设为系统信任根。

将与示意图对齐的正面、侧面、电池仓方形 PNG 分别命名为 `front.png`、`side.png`、`bay.png`，放入 `~/Library/Application Support/MacBasilisk V3X/Basilisk/` 后重启。缺图时显示示意图。应用内更新前在上级目录写入最近一次备份 `Upgrade.plist`，首次启动时补回缺失项并校验图片和按键映射。备份包含个人偏好，请勿上传。

### 侧键 4 录屏

在「自定义按键 → 侧面 → 侧键 4」选择「录屏 · 长按设置」。单击先框选区域，点击「录制」才开始。按 Esc 取消。录制时再次单击或点菜单栏停止。长按 0.6 秒后松开发送 ⇧⌘5，系统工具栏的选项和停止按钮独立管理从那里启动的录制。首次使用需允许屏幕录制。全局映射也可能由其他鼠标的相同按键触发。

### 电池续航

「电量记录」保留蓝牙和 2.4 GHz 的官方参考时长。累计在线满 1 小时、电量下降至少 3 个百分点且读数稳定后，首页显示个人粗估。计算方法为累计在线小时数 ÷ 已降百分点 × 当前电量百分数。超过 5 分钟的记录间隔不计，短暂闲置仍会计入。电量波动和样本不足会带来较大误差。

默认从本段记录的首次电量算起。如果装入新电池时第一次读数偏低，可在「电量记录」中选择按 100% 起算。此选择仅用于当前设备的本段记录。
