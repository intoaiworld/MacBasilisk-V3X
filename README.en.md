<img src="docs/mark.png" alt="" width="82">

# MacBasilisk V3X

[Website](https://intoaiworld.github.io/MacBasilisk-V3X/) · [Download DMG](https://github.com/intoaiworld/MacBasilisk-V3X/releases/download/v1.0.0-beta.5/MacBasilisk-V3X-1.0.0-beta.5.dmg) · [v1.0.0-beta.5](https://github.com/intoaiworld/MacBasilisk-V3X/releases/tag/v1.0.0-beta.5)

[简体中文](README.md) · [Privacy](PRIVACY.md) · [Report an issue](https://github.com/intoaiworld/MacBasilisk-V3X/issues)

A native macOS menu bar utility for the **Razer Basilisk V3 X HyperSpeed**. This independent fork of [MacRazer](https://github.com/SorcRR/MacRazer) is maintained by intoaiworld. It is unaffiliated with Razer. The interface is primarily Simplified Chinese. No Synapse installation is required.

<p align="center"><img src=".github/screenshots/basilisk.png" width="345" alt="Battery and sensitivity controls"></p>

Check battery history, estimated runtime and available lighting controls. Select a button on the top or side diagram to assign middle click or buttons 4 and 5. Left and right clicks are reserved. Trigger and battery bay labels are informational. Bluetooth does not offer polling rate adjustment. If DPI is read-only, use the physical DPI button. Features depend on firmware and transport.

![Button mapping with simulated data](.github/screenshots/mapping.png)

Screens use simulated data and programmatically drawn diagrams. The beta is self-signed and not notarized by Apple. macOS may block it. Verify the source before dragging the app to Applications.

## Build

Use Xcode 26 or newer with the macOS 26 SDK. Deployment target is macOS 13. Older systems use fallback controls. Compatibility across all OS and firmware versions has not been verified.

```sh
git clone https://github.com/intoaiworld/MacBasilisk-V3X.git
cd MacBasilisk-V3X
swift test
./Scripts/build-app.sh
open "MacBasilisk V3X.app"
```

The script builds for Apple Silicon and Intel. Quit other mouse utilities first. Back up any app with the same name. This fork has a separate bundle identifier and storage directory. Settings and permissions do not migrate automatically. Review [permission implications](PRIVACY.md) before enabling global mapping.

See [CONTRIBUTING.md](CONTRIBUTING.md), [LICENSE](LICENSE) and [NOTICE.md](NOTICE.md). This fork retains the upstream GPL v2 license and per-file licensing notices, including attribution for protocol work from [OpenRazer](https://github.com/openrazer/openrazer).

The GitHub Sponsor button and in-app upstream donation links support SorcRR, the author of MacRazer.

### Updates

Beta builds from beta.3 can install newer releases signed with the same certificate. Automatic installation is opt-in. A change of signing identity may require new permissions. In-app updates back up preferences and optional local images in `~/Library/Application Support/MacBasilisk V3X/Upgrade.plist`. Keep this file private. Place aligned square PNGs in the adjacent Basilisk folder as front.png, side.png and bay.png.

### Side button 4

Select 录屏 · 长按设置 for side button 4. Click to select an area, then press Record. Escape cancels. Click again during recording to stop. Hold for 0.6 seconds and release for the independent macOS Screenshot toolbar (Shift-Command-5). Screen recording permission is required.

### Battery estimates

After at least one observed hour, a drop of three percentage points and a stable reading, the dashboard estimates remaining hours from observed hours divided by percentage points lost, multiplied by the current percent. Gaps over five minutes are excluded. Short idle periods count. Early projections may vary widely. Battery history shows the manufacturer ratings and an optional 100% starting point for a fresh AA in the current observation window.
