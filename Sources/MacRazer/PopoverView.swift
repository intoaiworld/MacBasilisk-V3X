// SPDX-License-Identifier: GPL-2.0-or-later
// Modified for MacBasilisk V3X by liuru96 on 2026-12-22.
// Part of MacRazer, a control app for Razer mice on macOS. See LICENSE and NOTICE.md.

import SwiftUI
import AppKit
import MacRazerHoliday

/// Reports the main page's measured height so the popover can size to it.
private struct HeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// A colour with one value for light surfaces and one for dark, picked by whatever the view is
/// drawn in. The popover and windows can be either, depending on Settings › Appearance.
private func adaptive(light: NSColor, dark: NSColor) -> Color {
    Color(nsColor: NSColor(name: nil) { $0.isDark ? dark : light })
}

extension Color {
    /// Razer brand green (#44D62C) — the single accent, as a fill: slider, active chip/segment,
    /// switches. The same in light and dark. For green text or icons use `razerGreenText`.
    static let razerGreen = Color(nsColor: NSColor(hex: 0x44D62C))
    /// Green for text and icons. The brand green is too light to read on a light background,
    /// so light surfaces get a darker green (#23891A).
    static let razerGreenText = adaptive(light: NSColor(hex: 0x23891A), dark: NSColor(hex: 0x44D62C))
    /// Text and icons drawn on a `razerGreen` fill. Dark in every theme: white on #44D62C is
    /// only about 1.9:1 contrast.
    static let onRazerGreen = Color(nsColor: NSColor(hex: 0x0D2B07))
    /// A deep green for a chosen chip (`ChipPicker`), with white text on it. The same in light
    /// and dark.
    static let razerGreenDeep = Color(nsColor: NSColor(hex: 0x155C10))
    /// Burgundy, the fill of the "Leave a Tip" button, with white text on it (about 9:1). The
    /// same in light and dark, so the one ask in the app looks the same in every theme.
    static let tipBurgundy = Color(nsColor: NSColor(hex: 0x8F1C33))
    /// The logo's green: brighter than the brand green so it pops on dark, and the darker
    /// text green on light, where a bright green washes out.
    static let razerGreenBright = adaptive(light: NSColor(hex: 0x23891A), dark: NSColor(hex: 0x6BFF40))
    /// The Bluetooth chip's colour. System blue is too dark to read on a dark background,
    /// and this lighter blue too pale on a light one.
    static let bluetoothBlue = adaptive(light: NSColor(hex: 0x0A64D6), dark: NSColor(hex: 0x78B8FF))
    // Lighting swatch hues, shared with the DPI stage chips. A true red: SwiftUI `.red` is
    // a warm orange-red.
    static let swatchRed = Color(red: 1.0, green: 0.0, blue: 0.0)
    static let swatchYellow = Color(red: 1.0, green: 0.85, blue: 0.0)
    static let swatchCyan = Color(red: 0.0, green: 0.8, blue: 1.0)
    static let swatchBlue = Color(red: 0.15, green: 0.35, blue: 1.0)
    // Battery *state* uses Apple system colors (meaning), never the brand green.
    static let batteryFull = Color(red: 0x34 / 255, green: 0xC7 / 255, blue: 0x59 / 255)
    static let batteryMid = Color(red: 0xFF / 255, green: 0x9F / 255, blue: 0x0A / 255)
    static let batteryLow = Color(red: 0xFF / 255, green: 0x45 / 255, blue: 0x3B / 255)
}

struct PopoverView: View {
    @ObservedObject var controller: MouseController
    @ObservedObject var remapper: ButtonRemapper
    @ObservedObject var updateChecker: UpdateChecker
    @ObservedObject var launchAtLogin: LaunchAtLogin
    /// Settings › Appearance; only the Razer Green glass edge is drawn here. The rest is the
    /// popover's appearance and backdrop, which the app delegate sets.
    @ObservedObject var appearance: AppearanceSettings
    /// Whether to show the card asking for a device test; see `SupportPromptPolicy`.
    @ObservedObject var supportPrompt: SupportPrompt = .shared
    /// Razer keyboards and mousepads plugged in next to the mouse, a card each.
    @ObservedObject var accessories: Accessories = .shared
    /// Razer's software, named in a notice while the mouse is failing.
    @ObservedObject var razerSoftware: RazerSoftwareWatch = .shared
    /// The December decorations (`MacRazerHoliday`). Off season every holiday view here is
    /// empty and the popover is exactly as it always is.
    @ObservedObject private var holiday: Holiday = .shared
    @Environment(\.colorScheme) private var colorScheme
    /// Opening a window is the owner's job — the popover doesn't know about window controllers.
    /// Deliberately not defaulted: a no-op default would let a future call site forget the
    /// handler and ship a gear button that depresses and does nothing, with no compiler error.
    /// The preview passes an explicit `{}`.
    var onOpenSettings: () -> Void
    /// Opens the device test, from the support card or the "协助测试" link on an untested
    /// mouse or one with limited support.
    /// Not defaulted, for the same reason as `onOpenSettings`.
    var onOpenDeviceTest: () -> Void
    /// Opens the device test straight into its Bluetooth test, from the notice for a mouse on
    /// Bluetooth that MacRazer can't control there. Not defaulted, for the same reason.
    var onTestOverBluetooth: () -> Void
    /// Opens the lighting test for an untested keyboard or mousepad, from its card.
    /// Not defaulted, for the same reason as `onOpenSettings`.
    var onTestAccessory: (AccessoryController) -> Void
    /// For `render-ui stages`: open with the DPI card in Edit mode.
    var onOpenMapping: (() -> Void)? = nil
    var previewEditingStages = false
    @State private var manualDPI = ""
    private func adjustBasilisk(_ n: Int) {
        let limited = min(controller.deviceMaxDPI,max(100,n))
        let next = min(controller.deviceMaxDPI,((limited + 25) / 50) * 50)
        dpiValue = Double(next)
        commitDPI(dpiValue)
        manualDPI = ""
    }
    private var newHeader: some View {
        HStack {
            Text("MacBasilisk V3X").font(.system(size:16,weight:.semibold))
            Spacer()
            HStack(spacing:4) {
                Button { appearance.theme = basiliskDark ? .light : .dark } label: {
                    Image(systemName:basiliskDark ? "sun.max" : "moon").frame(width:30,height:30)
                }.help("切换浅色或深色")
                Button(action:onOpenSettings) { Image(systemName:"slider.horizontal.3").frame(width:30,height:30) }.help("设置")
            }.buttonStyle(.plain).padding(2).modifier(GlassControl())
        }.padding(.horizontal,7)
    }
    @State private var detailRow = ""
    @State private var showPower = false
    @State private var showLink = false
    @State private var showDpiInfo = false
    @State private var panelContentHeight: CGFloat = 636
    @Environment(\.accessibilityReduceTransparency) private var reduceGlass
    private var basiliskDark: Bool { appearance.theme != .light }
    private var basiliskMint: Color { Color(red:0.67,green:1,blue:0.55) }
    private var panelShade: Color { basiliskDark ? Color.black.opacity(0.115) : Color.white.opacity(0.35) }
    private var panelEdge: Color { Color.primary.opacity(0.15) }
    private var ink: Color { Color.primary.opacity(0.82) }

    private var shell: some View {
        let dark = [0x516e6a,0x355e58,0x164741,0x0c302e]
        let pale = [0xf2faf5,0xd9eee6,0xc6e4db,0xd1e5df]
        return LinearGradient(colors:(basiliskDark ? dark : pale).map { Color(nsColor:NSColor(hex:UInt32($0))) },
                              startPoint:.topLeading,endPoint:.bottomTrailing)
            .opacity(appearance.glass && !reduceGlass ? 0.86 : 1)
    }

    private var basiliskHero: some View {
        HStack(spacing:15) {
            Image(nsImage:BasiliskPhoto.photos[.front]!).resizable().frame(width:131,height:131)
                .rotationEffect(.degrees(-16)).shadow(color:.black.opacity(0.38),radius:8,y:9).frame(width:105)
            VStack(alignment:.leading,spacing:6) {
                Text("Razer Basilisk V3X").font(.system(size:17,weight:.semibold))
                Button { showLink.toggle() } label: {
                    HStack(spacing:5) {
                        Circle().fill(controller.connected ? basiliskMint : .secondary).frame(width:7,height:7)
                        Text(ChineseDisplay.label(headerSubtitle)+" · "+(controller.deviceIsBluetooth ? "蓝牙" : "2.4 GHz"))
                        Image(systemName:"chevron.down").font(.system(size:9))
                    }.font(.system(size:12)).foregroundStyle(ink)
                }.buttonStyle(.plain).popover(isPresented:$showLink) {
                    Text("使用鼠标底部开关切换蓝牙和 2.4 GHz 模式。使用接收器时请先插入电脑。").frame(width:220).padding()
                }
                Button { showPower.toggle() } label: {
                    HStack(spacing:10) {
                        Text(controller.batteryPercent.map { "\($0)%" } ?? "—").font(.system(size:29,weight:.semibold)).monospacedDigit()
                        batteryGauge
                    }
                }.buttonStyle(.plain).padding(.top,3).help("电源管理")
                .popover(isPresented:$showPower) { powerManagementContent.frame(width:300).padding() }
                Text(batterySubtitle).font(.system(size:12)).foregroundStyle(ink).lineLimit(2)
            }
            Spacer(minLength:0)
        }.frame(height:148)
    }

    private var panelDpi: some View {
        let free = controller.supportsFreeDPI && controller.connected
        let writable = controller.supportsDPIWrites && controller.connected && !controller.isUpdatingDpiStages
        let value = Int(dpiValue)
        let ceiling = max(150,controller.deviceMaxDPI)
        return VStack(spacing:10) {
            HStack(spacing:7) {
                Label("鼠标灵敏度",systemImage:"scope").font(.system(size:14,weight:.medium))
                Spacer()
                Group {
                    if free {
                        TextField("",text:Binding(get:{ manualDPI.isEmpty ? String(value) : manualDPI },set:{ manualDPI = String($0.filter(\.isNumber).prefix(5)) }))
                            .textFieldStyle(.plain).multilineTextAlignment(.trailing)
                            .onSubmit { if let n = Int(manualDPI) { adjustBasilisk(n) } }
                    } else {
                        Text(String(value)).frame(maxWidth:.infinity,alignment:.trailing)
                    }
                }.font(.system(size:19,weight:.semibold)).monospacedDigit().frame(width:74,height:29)
                    .padding(.horizontal,7).background(panelShade,in:RoundedRectangle(cornerRadius:10))
                    .overlay(RoundedRectangle(cornerRadius:10).stroke(panelEdge))
                Text("DPI").font(.system(size:11,weight:.semibold)).foregroundStyle(ink)
            }
            HStack(spacing:10) {
                Button { if free { adjustBasilisk(value-50) } else { showDpiInfo=true } } label: { Image(systemName:"minus").frame(width:20,height:22) }
                GeometryReader { g in
                    let span = max(1,g.size.width-22)
                    let x = span * min(1,max(0,(dpiValue-100)/Double(ceiling-100)))
                    ZStack(alignment:.leading) {
                        Capsule().fill(Color.primary.opacity(0.2)).frame(height:5)
                        Capsule().fill(basiliskMint).frame(width:x+11,height:5)
                        Capsule().fill(LinearGradient(colors:[.white,Color(white:0.89)],startPoint:.top,endPoint:.bottom))
                            .frame(width:22,height:18).shadow(color:.black.opacity(0.28),radius:4,y:2).offset(x:x)
                    }.frame(height:24).contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance:0).onChanged { v in
                        guard free else { return }
                        manualDPI = ""
                        let fraction = min(1,max(0,(v.location.x-11)/span))
                        dpiValue = 100+(fraction*Double(ceiling-100)/50).rounded()*50
                    }.onEnded { _ in
                        if free { adjustBasilisk(Int(dpiValue)) } else { showDpiInfo = true }
                    })
                }.frame(height:24)
                Button { if free { adjustBasilisk(value+50) } else { showDpiInfo=true } } label: { Image(systemName:"plus").frame(width:20,height:22) }
            }.buttonStyle(.plain).font(.system(size:14,weight:.semibold))
            .help(free ? "拖动调节 DPI" : "当前连接仅显示灵敏度，点按查看说明")
            HStack(spacing:2) {
                ForEach(Array(displayedStages.enumerated()),id:\.offset) { index,v in
                    let selected = v == value
                    Button {
                        guard writable else { showDpiInfo = true; return }
                        manualDPI = ""; dpiValue = Double(v); controller.selectDPIStage(index,value:v)
                    } label: {
                        Text(String(v)).font(.system(size:12,weight:.semibold))
                            .frame(maxWidth:.infinity).frame(height:29)
                            .foregroundStyle(selected ? Color.black : Color.primary)
                            .background(selected ? basiliskMint : .clear,in:Capsule())
                            .contentShape(Capsule())
                    }.buttonStyle(.plain)
                }
            }.padding(3).background(panelShade,in:Capsule())
            HStack {
                Text("100 – \(ceiling.formatted(.number.locale(Locale(identifier:"en_US")))) DPI  ·  每次 50")
                Spacer()
                Button {
                    if writable && controller.supportsDpiStageEditing { editingDpiStages = true }
                    else { showDpiInfo = true }
                } label: {
                    Text(writable ? "编辑档位 ›" : "只读 · 查看原因 ›")
                }.buttonStyle(.plain)
                .popover(isPresented:$showDpiInfo) {
                    Text(!controller.connected ? "请先唤醒鼠标并重新连接。" : controller.dpiStagesReadOnly ? "蓝牙返回的档位信息不完整，暂时只能读取。可用鼠标上的 DPI 键切换，或改用 2.4 GHz 接收器调节。" : "蓝牙模式按档位切换。点击编辑档位可修改数值，连续调节请使用 2.4 GHz 接收器。").frame(width:230).fixedSize(horizontal:false,vertical:true).padding()
                }
            }.font(.system(size:12)).foregroundStyle(ink)
        }.padding(.horizontal,4).padding(.vertical,6)
    }

    private func panelRow(_ title:String,_ symbol:String,_ value:String,_ key:String) -> some View {
        Button {
            if key == "keys" { onOpenMapping?(); return }
            withAnimation(.easeInOut(duration:0.18)) { detailRow = detailRow == key ? "" : key }
        } label: {
            HStack(spacing:11) {
                Image(systemName:symbol).frame(width:19)
                Text(title).font(.system(size:14,weight:.medium))
                Spacer(minLength:2)
                if key == "light" && brightnessValue > 0 { Circle().fill(color).frame(width:9,height:9) }
                Text(value).font(.system(size:13)).foregroundStyle(ink).lineLimit(1)
                Image(systemName:"chevron.right").font(.system(size:11)).foregroundStyle(ink)
                    .rotationEffect(.degrees(detailRow == key ? 90 : 0))
            }.padding(.horizontal,15).frame(height:47).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    private var panelRows: some View {
        VStack(spacing:0) {
            panelRow("响应速度（回报率）","gauge.with.dots.needle.50percent",controller.supportsPollRate ? "\(displayedPollRate) Hz" : "蓝牙 · 不可调","rate")
            if detailRow == "rate" {
                if controller.supportsPollRate { pollContent.padding(12) }
                else { Text("回报率是鼠标每秒报告位置的次数。使用 2.4 GHz 接收器可调节，蓝牙模式不支持。").font(.callout).fixedSize(horizontal:false,vertical:true).padding(12) }
            }
            Divider()
            panelRow("灯光","sun.max",controller.deviceIsBluetooth && brightnessValue > 0 ? "常亮 · \(Int(brightnessValue))%" : lightingSummary,"light")
            if detailRow == "light" { lightingContent.padding(12).disabled(!controller.connected) }
            Divider()
            panelRow("自定义按键","computermouse",buttonsSummary.isEmpty ? "未映射" : buttonsSummary,"keys")
            Divider()
            panelRow("配置方案","square.3.layers.3d",controller.supportsProfiles ? profilesSummary : "蓝牙 · 不可用","profiles")
            if detailRow == "profiles" {
                if controller.supportsProfiles { profilesContent.padding(12) }
                else { Text("请使用 2.4 GHz 接收器保存或应用配置方案。").font(.callout).padding(12) }
            }
        }.background(panelShade,in:RoundedRectangle(cornerRadius:21))
            .overlay(RoundedRectangle(cornerRadius:21).stroke(panelEdge).allowsHitTesting(false))
    }

    private var basiliskDashboard: some View {
        let cap = max(380,(NSScreen.main?.visibleFrame.height ?? 760)-48)
        return ScrollView(.vertical,showsIndicators:false) {
            VStack(spacing:0) {
                newHeader
                basiliskHero.padding(.top,5).padding(.bottom,9)
                Divider()
                if inStageEditMode && controller.supportsDPIWrites { dpiCard.padding(.vertical,10) }
                else { panelDpi.padding(.vertical,11) }
                panelRows
                HStack {
                    Button { page = .usage } label: { Label("电量记录",systemImage:"chart.xyaxis.line") }
                    Spacer()
                    Button { refreshDevices() } label: { Label(controller.isRefreshing ? "刷新中" : "刷新",systemImage:"arrow.clockwise") }
                        .disabled(controller.isRefreshing)
                }.font(.system(size:12)).buttonStyle(.plain).foregroundStyle(ink).padding(.horizontal,7).padding(.top,16)
                if let version = updateChecker.latestVersion { updateCard(version).padding(.top,10) }
                if case .heldByAnotherApp? = mouseNotice { heldByAnotherAppNotice }
                if case .razerSoftware(let names)? = mouseNotice { razerSoftwareNotice(names) }
                accessoriesSection
            }.padding(.horizontal,20).padding(.top,19).padding(.bottom,19)
            .frame(width:390).fixedSize(horizontal:false,vertical:true)
            .background(GeometryReader { geo in
                Color.clear.onAppear { panelContentHeight = geo.size.height }
                    .onChangeCompat(of:geo.size.height) { _,h in panelContentHeight = h }
            })
        }.frame(width:390,height:min(cap,panelContentHeight))
        .overlay(RoundedRectangle(cornerRadius:30).strokeBorder(.white.opacity(0.31),lineWidth:1).allowsHitTesting(false))
        .clipShape(RoundedRectangle(cornerRadius:30))
        .environment(\.colorScheme,basiliskDark ? .dark : .light)
        .onDisappear { detailRow = ""; manualDPI = "" }
    }

    enum Page { case main, color, lights, buttons, usage, profiles, whatsNew, leaderboard }
    @State private var page: Page = .main
    /// The popover is on screen. Its hosting controller outlives each showing, so views here
    /// stay mounted while it's closed; anything periodic has to check this.
    @State private var isShown = false
    @State private var isAddingProfile = false
    @State private var newProfileName = ""
    @State private var dpiValue: Double = 1600
    @State private var brightnessValue: Double = 100
    /// The main slider sent a level the mouse hasn't confirmed yet.
    @State private var brightnessWaiting = false
    /// Local mirror of `controller.lightingColor` — only because `ColorPickerPage` needs a
    /// `Binding<Color>`. The controller's published value is the source of truth (lighting
    /// state is device-confirmed there); this follows it via `onChange`.
    @State private var color: Color = .razerGreen
    /// Which device the colour page sets: the mouse, or one accessory's own colour.
    @State private var colorTarget: ColorTarget = .mouse
    enum ColorTarget: Equatable {
        case mouse
        case accessory(AccessoryController.ID)
    }
    /// The colour page's colour while it sets an accessory. Seeded from the accessory when
    /// the page opens.
    @State private var accessoryColor: Color = .razerGreen
    /// Wave speed slider, 0 (slowest) to 1 (fastest); see `WaveSpeed`.
    @State private var waveSpeedValue = 0.5
    /// Recallable custom DPI — persisted per-mouse, and never above the mouse's max.
    @State private var customDPI: Int = 8000
    @State private var editingDpiStage: Int?
    /// The DPI card's Edit mode: clicking a stage chip opens its editor instead of selecting it.
    /// Read through `inStageEditMode`, which drops it when the mouse can't be edited any more.
    @State private var editingDpiStages = false
    private var inStageEditMode: Bool { editingDpiStages && controller.supportsDpiStageEditing }
    @State private var dpiStageDraft = ""
    /// The open stage's value when its editor opened, to tell an untouched field from an edit.
    @State private var dpiStageOriginal = ""
    /// A stage clicked while the open one was being saved: its editor opens once the save ends.
    @State private var pendingDpiStageEdit: Int?
    @State private var dpiStageError: String?
    @FocusState private var dpiStageFieldFocused: Bool
    @State private var versionHovered = false
    @State private var gearHovered = false
    @State private var tipHovered = false

    /// The mouse's rates (`RazerDevices.pollingRates`): the classic three, or up to 8000 Hz on
    /// a polling_rate2 mouse. On a classic mouse 250 Hz joins once the mouse was read at it
    /// (`offersQuarterPollRate`), so the chip stays to go back to.
    private var pollRates: [Int] {
        Self.pollRates(pid: controller.deviceID,
                       showsQuarter: controller.offersQuarterPollRate || controller.pollRate == 250)
    }

    /// `pollRates` without the view, for tests.
    nonisolated static func pollRates(pid: Int?, showsQuarter: Bool) -> [Int] {
        let rates = RazerDevices.pollingRates(pid: pid)
        guard showsQuarter, !rates.contains(250) else { return rates }
        return (rates + [250]).sorted()
    }
    /// DPI chips for a mouse whose stages weren't read: none past what it can do.
    nonisolated static func defaultStages(maxDPI: Int) -> [Int] {
        [400, 800, 1600, 3200, 6400].filter { $0 <= maxDPI }
    }
    /// The connected mouse's actual configured DPI stages, or sensible defaults.
    private var displayedStages: [Int] {
        controller.dpiStages.isEmpty ? Self.defaultStages(maxDPI: controller.deviceMaxDPI) : controller.dpiStages
    }
    /// Popover sizes to the MAIN page content (no empty space); sub-pages match that height
    /// (but never less than `subPageMinHeight`). Buttons page scrolls if taller; colour page
    /// is centred.
    /// One column, or two (`PopoverLayout`): the mouse's status on the left, its settings on
    /// the right, and accessories under whichever column has room. Wide rather than tall, so
    /// it fits under the menu bar on a 13-inch screen with more than the mouse plugged in.
    private var twoColumns: Bool {
        !controller.isBasiliskX && PopoverLayout.usesTwoColumns(preferred: appearance.twoColumns, hasMouse: !noMouse,
                                     accessories: accessories.available.count)
    }
    private var popoverWidth: CGFloat { controller.isBasiliskX ? 390 : twoColumns ? PopoverLayout.twoColumnWidth : PopoverLayout.oneColumnWidth }
    /// The page's 12 pt inset and the 10 pt gap between the columns.
    private var columnWidth: CGFloat { (popoverWidth - 24 - 10) / 2 }
    /// Sub-pages are one column of text and controls. In two columns they get the Buttons
    /// and Profiles windows' width, centred.
    private var subPageWidth: CGFloat { twoColumns ? 440 : PopoverLayout.oneColumnWidth }
    /// With its sections collapsed the main page can be short, and sub-pages that scroll (the
    /// usage charts, the button list) would be squeezed into it. Below this they grow instead.
    /// Not the colour page: it's a fixed-size picker, centred, and would only gain empty space.
    private let subPageMinHeight: CGFloat = 560
    /// The colour page only needs room for the picker itself: about 345 pt in one column with
    /// a device line (the tallest it gets). A main page with no mouse and one collapsed
    /// accessory can be shorter, so the page grows to this instead of clipping the slider.
    private let colorPageMinHeight: CGFloat = 360
    @State private var mainHeight: CGFloat = 0
    /// The corner radius NSPopover gives its body, so the green edge sits on the outline.
    /// Measured from a capture on macOS 26; the content view is exactly the body.
    static let popoverCornerRadius: CGFloat = 10

    var body: some View {
        ZStack {
            switch page {
            case .main: mainPage.transition(.move(edge: .leading))
            case .color: colorPage.transition(.move(edge: .trailing))
            case .lights: lightsPage.transition(.move(edge: .trailing))
            case .buttons: buttonsPage.transition(.move(edge: .trailing))
            case .usage: usagePage.transition(.move(edge: .trailing))
            case .profiles: profilesPage.transition(.move(edge: .trailing))
            case .whatsNew: whatsNewPage.transition(.move(edge: .trailing))
            case .leaderboard: leaderboardPage.transition(.move(edge: .trailing))
            }
        }
        .frame(width: popoverWidth)
        .background {
            if controller.isBasiliskX {
                shell.clipShape(RoundedRectangle(cornerRadius: 30))
                    .background(DashboardGlass().allowsHitTesting(false))
            }
        }
        .frame(height: page == .main ? nil : (mainHeight > 0 ? max(mainHeight, page == .color ? colorPageMinHeight : subPageMinHeight) : nil))
        // While a sub-page is showing, the main page is unmounted and the preference reverts
        // to its 0 default — keep the last real measurement so sub-pages stay locked to the
        // main page's height instead of resizing once the transition finishes.
        .onPreferenceChange(HeightKey.self) { if $0 > 0 { mainHeight = $0 } }
        .animation(.easeInOut(duration: 0.26), value: page)
        // Wider by a branch each side while the decorations are on; the pages keep their width.
        .holidayPopoverDecorations()
        .overlay {
            if appearance.look(systemIsDark: colorScheme == .dark).hasGreenEdge {
                // Follows the body's rounded outline; the arrow above it has no edge.
                RoundedRectangle(cornerRadius: Self.popoverCornerRadius)
                    .strokeBorder(Color.razerGreen.opacity(0.45), lineWidth: 1)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
        }
        // Closing the popover resets navigation: reopening onto a stale sub-page (whose
        // gating card may have been disabled in the meantime — e.g. Profiles after a
        // disconnect) is disorienting.
        // The accessory the colour page sets was unplugged or couldn't be opened again: there's
        // nothing left to set.
        .onChangeCompat(of: accessories.available.map(\.id)) { _, ids in
            if page == .color, case .accessory(let id) = colorTarget, !ids.contains(id) { page = .main }
        }
        // Another mouse took this one's place, or only one light answers now.
        .onChangeCompat(of: controller.separateLights.isEmpty) { _, none in
            if page == .lights, none { page = .main }
        }
        // Like the mouse's colour on the main page: the wheel shows what the accessory runs,
        // after a failed write or a Follow mouse change too.
        .onChangeCompat(of: colorTargetAccessory?.lighting.color) { _, new in
            if let new { accessoryColor = new.swiftUIColor }
        }
        .onAppear {
            isShown = true
            if previewEditingStages { editingDpiStages = true }
        }
        .onDisappear { page = .main; isShown = false; detailRow = ""; editingDpiStages = false; cancelDpiStageEdit() }
    }

    // MARK: Sub-pages

    /// The accessory the colour page sets, while it sets one that's still plugged in.
    private var colorTargetAccessory: AccessoryController? {
        guard case .accessory(let id) = colorTarget else { return nil }
        return accessories.accessory(id)
    }

    /// The effect a pick on the colour page lands on, mouse or accessory: the same rule the
    /// controllers send by, so the wheel goes live exactly when the write won't be Breathing.
    private var colorTargetEffect: LightingEffect {
        if let accessory = colorTargetAccessory {
            return (accessory.latestLighting.effect ?? .staticColor).afterColorPick()
        }
        return controller.colorPickEffect
    }

    /// Which device the page sets, named once there's more than the mouse to choose from.
    private var colorPageDevice: ColorPickerPage.Device? {
        if let accessory = colorTargetAccessory {
            return .init(symbol: accessory.info.kind.symbol, name: accessory.info.name, kind: accessory.info.kind.label)
        }
        guard !accessories.available.isEmpty else { return nil }
        return .init(symbol: "computermouse", name: controller.deviceName ?? "鼠标", kind: "鼠标")
    }

    private var colorPage: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            ColorPickerPage(color: colorTargetAccessory == nil ? $color : $accessoryColor, device: colorPageDevice,
                            onBack: { page = .main }, live: colorTargetEffect != .breathing,
                            wide: twoColumns) { rgb in
                if let accessory = colorTargetAccessory { accessory.setColor(rgb) } else { controller.setColor(rgb) }
            }
            // One column: the picker's own width. Two: the wheel and the rest side by side.
            .frame(width: twoColumns ? popoverWidth : PopoverLayout.oneColumnWidth)
            .frame(maxWidth: .infinity)
            Spacer(minLength: 0)
        }
    }

    private var lightsPage: some View {
        ScrollView {
            LightsPage(lights: controller.separateLights, glow: lightGlow, enabled: controller.connected,
                       failedWrite: controller.lastWriteFailure, onBack: { page = .main },
                       onSet: { controller.setBrightness($1, led: $0) },
                       onMatchAll: { controller.setBrightness($0) })
                .frame(width: subPageWidth)
                .frame(maxWidth: .infinity)
        }
    }

    private var buttonsPage: some View {
        // Isolated behind .equatable() so the controller's legitimate periodic publishes
        // (a new battery sample every ~15s while discharging) can't re-render this subtree:
        // a re-render dismisses an open SwiftUI Menu, collapsing the shortcut picker while
        // the user is still choosing. This page only depends on the remapper, whose own
        // publishes (detected buttons, mappings) still update it normally.
        // In two columns the page spreads over the whole popover, in two columns of its own.
        ButtonsPage(controller: controller, remapper: remapper, width: popoverWidth, twoColumns: twoColumns,
                    onBack: { page = .main }).equatable()
    }

    private struct ButtonsPage: View, Equatable {
        let controller: MouseController
        let remapper: ButtonRemapper
        let width: CGFloat
        let twoColumns: Bool
        let onBack: () -> Void

        /// The closure is deliberately excluded: it's recreated on every parent render and
        /// always does the same thing (navigate back).
        nonisolated static func == (a: Self, b: Self) -> Bool {
            a.remapper === b.remapper && a.width == b.width && a.twoColumns == b.twoColumns
        }

        var body: some View {
            ScrollView {
                RemapView(remapper: remapper, controller: controller, onBack: onBack, width: width, twoColumns: twoColumns)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var usagePage: some View {
        ScrollView {
            UsageGraphView(controller: controller, onBack: { page = .main })
                .frame(width: subPageWidth)
                .frame(maxWidth: .infinity)
        }
    }

    /// The Santa leaderboard, Dec 1 to Jan 6, from the score line's link.
    /// Not in a ScrollView like the other pages when there's room: its list scrolls in a box of
    /// its own, under a header that stays put. A short popover (one column, no mouse) scrolls
    /// the whole page instead, so the cards and the footnote are always in reach.
    private var leaderboardPage: some View {
        // One page whichever way it lays out, so a change of height (a mouse unplugged, two
        // columns to one) never rebuilds it and loses a name being typed. With no axes the
        // ScrollView doesn't scroll and hands the page its own height.
        GeometryReader { geo in
            let pinned = geo.size.height >= Self.leaderboardPinnedMinHeight
            ScrollView(pinned ? [] : .vertical) {
                HolidayLeaderboardPage(onBack: { page = .main }, listScrolls: pinned)
                    .frame(width: subPageWidth)
                    .frame(maxWidth: .infinity, minHeight: pinned ? geo.size.height : nil,
                           maxHeight: pinned ? geo.size.height : nil, alignment: .top)
            }
        }
    }

    /// Room for the header, a join or rename card with its note, a few rows and the footnote
    /// (`render-leaderboard short`). A sub-page is at least this tall once the main page is
    /// measured; before that, or on a screen too short for it, the whole page scrolls.
    private static let leaderboardPinnedMinHeight: CGFloat = 560

    private var profilesPage: some View {
        ScrollView {
            ProfilesView(controller: controller, remapper: remapper, onBack: { page = .main }, width: subPageWidth)
                .frame(maxWidth: .infinity)
        }
    }

    /// ⌘R — the same shortcut the right-click menu's "Refresh Now" shows. Bound once for the
    /// whole main page rather than to a control inside one card, so it works whichever cards
    /// are showing (a mouse without a battery has no battery card and no refresh button).
    private var refreshShortcut: some View {
        Button("刷新") { refreshDevices() }
            .keyboardShortcut("r")
            .disabled(controller.isRefreshing)
            .opacity(0)
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var dashboardContent: some View {
        if controller.isBasiliskX { basiliskDashboard } else { legacyPanel }
    }

    private var legacyPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            headerCard
            HolidayHeadline()
            if let card = supportCard { supportCardView(card) }
            if let version = updateChecker.latestVersion { updateCard(version) }
            // Never both: an update waiting to be installed is the more useful thing to say
            // than one that already was.
            else if updateChecker.justUpdatedTo != nil { updatedCard }
            // A Razer mouse on Bluetooth can't be controlled (no control protocol over BT) —
            // explain it instead of just showing "offline".
            switch mouseNotice {
            case .bluetooth?: bluetoothNotice
            case .heldByAnotherApp?: heldByAnotherAppNotice
            case .razerSoftware(let names)?: razerSoftwareNotice(names)
            case nil: EmptyView()
            }
            // The holiday banner, or the last-day notice: only when the app has nothing of its
            // own to say. Its notices, and setting up permissions, always come first.
            if supportCard == nil, updateChecker.latestVersion == nil, updateChecker.justUpdatedTo == nil,
               mouseNotice == nil, !needsPermission {
                HolidayNotice(themeName: appearance.theme.title)
            }
            // Nothing to put beside the no-mouse card: it says what to do, across the page.
            if twoColumns && !(noMouse && accessories.available.isEmpty) {
                // Status on the left, settings on the right. Accessories go under the status,
                // where there's room, or on the right when there's no mouse to fill it.
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 10) {
                        statusCards
                        // From Dec 24: one line for the presents, which open in their own window.
                        HolidayPresentsRow()
                        if !noMouse { accessoriesSection }
                    }
                    .frame(width: columnWidth, alignment: .top)
                    VStack(alignment: .leading, spacing: 10) {
                        if noMouse { accessoriesSection } else { mouseSettings }
                    }
                    .frame(width: columnWidth, alignment: .top)
                }
            } else {
                statusCards
                mouseSettings
                accessoriesSection
                HolidayPresentsRow()
            }
            HolidayScoreLine(onLeaderboard: { page = .leaderboard })
            // January, after the wrap-up first showed: back to its form for three days.
            HolidayFeedbackLink(days: HolidayWrapUp.popoverLinkDays)
                .padding(.horizontal, 4)
            footer
        }
        .padding(12)
    }

    private var mainPage: some View {
        dashboardContent
        .frame(width: popoverWidth)
        .background(refreshShortcut)
        .background(GeometryReader { g in Color.clear.preference(key: HeightKey.self, value: g.size.height) })
        .onAppear {
            lookForRazerSoftwareIfFailing()
            if controller.dpi != 0 { dpiValue = Double(controller.dpi) }
            brightnessValue = Double(controller.brightness)
            brightnessWaiting = false
            syncSleepTimeoutValue()
            syncLowBatteryThresholdValue()
            loadCustomDPI()
            color = controller.lightingColor.swiftUIColor
            waveSpeedValue = WaveSpeed.fraction(fromByte: controller.waveSpeed)
        }
        .onChangeCompat(of: controller.lightingColor) { _, new in color = new.swiftUIColor }
        .onChangeCompat(of: controller.waveSpeed) { _, new in waveSpeedValue = WaveSpeed.fraction(fromByte: new) }
        .onChangeCompat(of: controller.dpi) { _, new in if new != 0 { dpiValue = Double(new) } }
        .onChangeCompat(of: controller.brightness) { _, new in
            brightnessValue = Double(new)
            brightnessWaiting = false
        }
        // A failed device write leaves the controller's values unchanged, so no value-driven
        // onChange fires — snap the optimistic slider state back to reality explicitly.
        .onChangeCompat(of: controller.connected) { _, _ in lookForRazerSoftwareIfFailing() }
        .onChangeCompat(of: controller.lastWriteFailure) { _, _ in
            lookForRazerSoftwareIfFailing()
            if controller.dpi != 0 { dpiValue = Double(controller.dpi) }
            brightnessValue = Double(controller.brightness)
            brightnessWaiting = false
            syncSleepTimeoutValue()
            syncLowBatteryThresholdValue()
            waveSpeedValue = WaveSpeed.fraction(fromByte: controller.waveSpeed)
        }
        // A half-typed profile name shouldn't survive its row closing and reappear later.
        .onChangeCompat(of: expandedSections.contains(.profiles)) { _, open in
            if !open { isAddingProfile = false }
        }
        // …or when the row disappears instead of closing (a mouse without profiles).
        .onChangeCompat(of: controller.supportsProfiles) { _, supported in
            if !supported { isAddingProfile = false }
        }
        .onChangeCompat(of: controller.deviceKey) { _, _ in loadCustomDPI() } // reload/clamp per mouse
        .onChangeCompat(of: controller.deviceMaxDPI) { _, _ in loadCustomDPI() }
        .onChangeCompat(of: controller.sleepTimeout) { _, _ in syncSleepTimeoutValue() }
        .onChangeCompat(of: controller.lowBatteryThreshold) { _, _ in syncLowBatteryThresholdValue() }
        // A write the mouse didn't keep leaves the value it holds, which may be the one the
        // slider was already showing before the drag: put the slider back on it.
        .onChangeCompat(of: controller.lastWriteFailure) { _, _ in
            syncSleepTimeoutValue()
            syncLowBatteryThresholdValue()
        }
    }

    /// The battery and DPI, or with no mouse, the card that says what to do.
    @ViewBuilder private var statusCards: some View {
        if noMouse {
            // A last reading is still worth showing (the snapshot is persisted, so most
            // returning users have one); the empty-state card still says what to do.
            if controller.lastBatterySnapshot != nil { batteryCard.opacity(0.55) }
            noMouseCard
        } else {
            // Battery stays readable (last-known) but dims when offline; its refresh button
            // stays active so you can retry.
            if controller.deviceHasBattery {
                batteryCard.opacity(controller.connected ? 1 : 0.55)
                    .holidayPeekSpot(.popover)
            }
            // Live mouse-config sections: dim AND disable while disconnected.
            dpiCard
                .disabled(!controller.connected)
                .opacity(controller.connected ? 1 : 0.45)
                .holidayPeekSpot(.popover)
        }
    }

    /// The mouse's settings rows. Dims with DPI, but its rows still open and close offline so
    /// the last-known settings stay readable; the controls inside them (and the Buttons page,
    /// which needs the mouse) are what's disabled.
    @ViewBuilder private var mouseSettings: some View {
        if !noMouse {
            settingsGroup
                .opacity(controller.connected ? 1 : 0.45)
        }
    }

    /// No mouse is known at all: never seen this session, or unplugged (which forgets its
    /// name). Not a sleeping or out-of-range one, which keeps its name and its dimmed
    /// controls. With no model to describe, those controls would be placeholders for a mouse
    /// that isn't there — every card disabled, the DPI chips showing defaults — so the page
    /// shows one card that says what to do, the way Control Center's Bluetooth module does
    /// with nothing paired.
    private var noMouse: Bool { controller.noMouseKnown }

    private var noMouseCard: some View {
        card {
            VStack(spacing: 8) {
                Image(systemName: "computermouse")
                    .font(.system(size: 26, weight: .light))
                    .foregroundStyle(.tertiary)
                Text(controller.heldByAnotherApp ? "其他应用正在使用此鼠标"
                     : needsPermission ? "MacBasilisk V3X 暂时无法检测到鼠标" : "未找到雷蛇鼠标")
                    .font(.system(size: 12.5, weight: .semibold))
                Text(controller.heldByAnotherApp ? "请解除其他应用对鼠标的独占控制，MacBasilisk V3X 会自动重新连接。"
                     : needsPermission
                     ? "请授予“输入监控”权限，以便与鼠标通信。"
                     : "请插入无线接收器、连接 USB 线，或移动鼠标将其唤醒。")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if needsPermission {
                    Button {
                        AppDelegate.openInputMonitoringSettings()
                    } label: {
                        Label("允许输入监控…", systemImage: "lock.shield")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(Color.razerGreenText)
                } else {
                    Button {
                        controller.refreshAll()
                    } label: {
                        Text(controller.isRefreshing ? "正在查找…" : "重新查找")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(controller.isRefreshing)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
    }

    /// The slider's position from what the mouse holds, pinned to the slider's span.
    private func syncSleepTimeoutValue() {
        guard let held = controller.sleepTimeout else { return }
        sleepTimeoutValue = RazerCommands.sliderPosition(held: held, in: RazerCommands.idleTimeRange)
    }

    private func syncLowBatteryThresholdValue() {
        guard let held = controller.lowBatteryThreshold else { return }
        lowBatteryThresholdValue = RazerCommands.sliderPosition(held: held, in: RazerCommands.lowBatteryThresholdRange)
    }

    private var supportsBasiliskBluetooth: Bool {
        controller.deviceIsBluetooth
            && controller.deviceID.map(RazerDevices.supportsStageEditing(pid:)) == true
    }

    // MARK: Custom DPI (per-mouse, clamped to the model's max)

    /// nil while no device key is known — persisting then would land in a "default" slot
    /// shared by every mouse and never migrated to the real key once it resolves.
    private var customDPIKey: String? {
        controller.deviceKey.map { "customDPI-\($0)" }
    }

    /// The DPI slider's value goes to the mouse: at the end of a drag, or once scrolling stops.
    private func commitDPI(_ value: Double) {
        let v = Int(value)
        controller.setDPI(v)
        if !displayedStages.contains(v) { saveCustomDPI(v) } // remember the manual value
    }

    private func loadCustomDPI() {
        let stored = customDPIKey.flatMap { UserDefaults.standard.object(forKey: $0) as? Int }
            ?? min(8000, controller.deviceMaxDPI)
        let clamped = min(max(stored, 100), controller.deviceMaxDPI) // reset if it exceeds this mouse's max
        customDPI = clamped
        if clamped != stored, let key = customDPIKey { UserDefaults.standard.set(clamped, forKey: key) }
    }

    private func saveCustomDPI(_ value: Int) {
        customDPI = value
        if let key = customDPIKey { UserDefaults.standard.set(value, forKey: key) }
    }

    // MARK: Header

    private var headerCard: some View {
        card {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9).fill(Color.razerGreenBright.opacity(0.20))
                    if holiday.isFestive {
                        HolidayHeaderIcon().frame(width: 24, height: 24)
                    } else {
                        Image(nsImage: MenuBarIcon.mouseModel(pid: controller.deviceID, razerCutout: controller.deviceHasLighting, pointSize: 20))
                            .renderingMode(.template)
                            .resizable().scaledToFit()
                            .frame(width: 19, height: 19)
                            .foregroundStyle(Color.razerGreenBright)
                    }
                }
                .frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text(controller.deviceName ?? controller.bluetoothMouse?.name
                         ?? controller.lastBatterySnapshot?.deviceName ?? "未连接鼠标")
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                    HStack(spacing: 5) {
                        Text(ChineseDisplay.label(headerSubtitle))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        if let ct = connectionType { connectionChip(ct) }
                    }
                    // Only where it helps: an unverified mouse. A verified one reaches the same
                    // test from the right-click menu, without the popover asking every time.
                    // The support card below says the same thing louder; once it's hidden or
                    // a report went out, this stays as the quiet way back.
                    if controller.connected && !controller.deviceSupported && supportCard == nil {
                        Button(action: onOpenDeviceTest) {
                            HStack(spacing: 3) {
                                Text("协助测试")
                                Image(systemName: "arrow.right").font(.system(size: 9, weight: .semibold))
                            }
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Color.razerGreenText)
                        }
                        .buttonStyle(.plain)
                    }
                }
                Spacer()
                Circle()
                    .fill(controller.connected ? Color.green : Color.secondary)
                    .frame(width: 8, height: 8)
                    .accessibilityLabel(controller.connected ? "已连接" : "未连接")
            }
        }
    }

    /// The mouse the support card is for, or nil when there's no card to show. Over Bluetooth
    /// only the card pointing at another link: the device test runs over the cable or dongle.
    private var supportCard: SupportPromptView.Card? {
        guard controller.connected, let pid = controller.deviceID, supportPrompt.showsCard(pid: pid) else { return nil }
        let card = SupportPromptView.card(pid: pid, retest: supportPrompt.isRetest(pid: pid), version: supportPrompt.version)
        return !controller.deviceIsBluetooth || card.otherLinksOnly ? card : nil
    }

    private func supportCardView(_ card: SupportPromptView.Card) -> some View {
        let pid = card.pid
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "checklist")
                    .foregroundStyle(Color.razerGreenText)
                    .font(.system(size: 14, weight: .semibold))
                VStack(alignment: .leading, spacing: 2) {
                    Text(card.title).font(.system(size: 12, weight: .semibold))
                    Text(card.detail)
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 8) {
                Spacer(minLength: 0)
                if card.otherLinksOnly {
                    // Nothing to run on this link: the card only points at another one. It
                    // gets no window each release, so the card has the lasting "no" itself.
                    Button("不再询问") { supportPrompt.markDeclined(pid: pid) }
                        .buttonStyle(.plain)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .help("不再提示测试此鼠标的其他连接方式。")
                    Button("知道了") { supportPrompt.hideCard(pid: pid) }
                        .buttonStyle(RazerProminentButtonStyle())
                        .controlSize(.small)
                        .help("下次更新前隐藏此卡片。")
                } else {
                    Button("暂不") { supportPrompt.hideCard(pid: pid) }
                        .buttonStyle(.plain)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .help("下次更新前隐藏此卡片，仍可在鼠标名称下点击“协助测试”。")
                    Button("开始测试", action: onOpenDeviceTest)
                        .buttonStyle(RazerProminentButtonStyle())
                        .controlSize(.small)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.razerGreenText.opacity(0.10), in: RoundedRectangle(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(Color.razerGreenText.opacity(0.28)))
    }

    private var headerSubtitle: String {
        let reconnecting: Bool = {
            if case .reconnecting = controller.bluetoothRecoveryState { return true }
            return false
        }()
        return PopoverStatus.headerSubtitle(connected: controller.connected, supported: controller.deviceSupported,
                                            listed: controller.deviceID.flatMap(RazerDevices.info(pid:)) != nil,
                                            reconnecting: reconnecting, onBluetooth: controller.bluetoothMouse != nil,
                                            deviceKnown: controller.deviceName != nil,
                                            held: controller.heldByAnotherApp)
    }

    /// The active control transport, shown as a small chip beside "已连接". Resolved from
    /// the registry — the PID identifies the link (wireless models enumerate under a
    /// different PID when cabled). The old `charging ⇒ wired` heuristic mislabeled every
    /// wired-only mouse as "2.4 GHz", since a wired mouse never reports charging.
    /// Bluetooth only reads "已连接" for models with Bluetooth control; any other Razer
    /// mouse on Bluetooth is surfaced separately (`bluetoothNotice`).
    private var connectionType: ConnectionChip? {
        guard controller.connected else { return nil }
        switch RazerDevices.connection(pid: controller.deviceID) {
        case .bluetooth:
            // Blue, the colour macOS and the mouse itself use for Bluetooth, so the link
            // reads at a glance as different from the green USB ones. A stronger fill than
            // theirs, or the blue is hard to read on the dark background.
            return ConnectionChip(symbol: "dot.radiowaves.left.and.right", label: RazerConnection.bluetooth.label,
                                  tint: .bluetoothBlue, fillOpacity: 0.3)
        case .wired:
            return ConnectionChip(symbol: "cable.connector", label: RazerConnection.wired.label)
        case .wirelessDongle:
            // `charging` implies a USB-C cable is attached, even though control still
            // flows through the dongle's PID.
            return controller.charging
                ? ConnectionChip(symbol: "cable.connector", label: RazerConnection.wired.label)
                : ConnectionChip(symbol: "antenna.radiowaves.left.and.right",
                                 label: RazerConnection.wirelessDongle.label)
        case nil:
            return ConnectionChip(symbol: "cable.connector", label: RazerConnection.unknownLabel)
        }
    }

    /// How a link's chip looks: green for the USB links, blue for Bluetooth.
    private struct ConnectionChip {
        let symbol: String
        let label: String
        var tint: Color = .razerGreenText
        var fillOpacity: Double = 0.15
    }

    private func connectionChip(_ ct: ConnectionChip) -> some View {
        HStack(spacing: 3) {
            Image(systemName: ct.symbol).font(.system(size: 8.5, weight: .bold))
            Text(ct.label).font(.system(size: 9.5, weight: .semibold))
        }
        .foregroundStyle(ct.tint)
        .padding(.horizontal, 5).padding(.vertical, 1.5)
        .background(ct.tint.opacity(ct.fillOpacity), in: Capsule())
    }

    /// Shown when a Razer mouse is on Bluetooth but not under control: either a model with no
    /// Bluetooth control (switch modes), or a supported one MacRazer can't reach right now.
    private var bluetoothNoticeText: String {
        switch controller.bluetoothMouse {
        case .accessDenied(let name):
            return "\(name) 支持蓝牙控制。请在“系统设置 → 隐私与安全性 → 蓝牙”中允许 MacBasilisk V3X 访问蓝牙。"
        case .connecting(let name):
            return "暂时无法通过蓝牙连接 \(name)，将继续尝试。"
        case .needsModeSwitch(let name):
            return "暂不支持通过蓝牙控制 \(name)。请使用 2.4 GHz 接收器或 USB-C，也可以协助测试蓝牙。"
        case nil:
            return ""
        }
    }

    private var bluetoothNotice: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "dot.radiowaves.left.and.right")
                .foregroundStyle(Color.batteryMid)
                .font(.system(size: 13, weight: .semibold))
            VStack(alignment: .leading, spacing: 2) {
                Text("已通过蓝牙连接").font(.system(size: 12, weight: .semibold))
                Text(bluetoothNoticeText)
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if case .needsModeSwitch? = controller.bluetoothMouse {
                    Button("测试蓝牙连接", action: onTestOverBluetooth)
                        .buttonStyle(.link)
                        .font(.system(size: 11, weight: .medium))
                        .padding(.top, 2)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.batteryMid.opacity(0.12), in: RoundedRectangle(cornerRadius: 13))
    }

    private var mouseNotice: PopoverStatus.Notice? {
        PopoverStatus.notice(connected: controller.connected, onBluetooth: controller.bluetoothMouse != nil,
                             held: controller.heldByAnotherApp, noMouse: noMouse,
                             razerSoftware: razerSoftware.names, mouseTrouble: mouseTrouble)
    }

    private var mouseTrouble: Bool {
        PopoverStatus.mouseTrouble(connected: controller.connected, deviceKnown: controller.deviceName != nil,
                                   hasBattery: controller.deviceHasBattery, held: controller.heldByAnotherApp,
                                   onBluetooth: controller.bluetoothMouse != nil,
                                   lastWriteFailure: controller.lastWriteFailure,
                                   connectedSince: controller.connectedSince, now: Date())
    }

    /// Only while the mouse is failing: the notice needs both, and the look isn't free.
    private func lookForRazerSoftwareIfFailing() {
        if mouseTrouble { razerSoftware.refresh() }
    }

    private func razerSoftwareNotice(_ names: [String]) -> some View {
        WarningBanner(title: "雷蛇软件可能会干扰 MacBasilisk V3X", detail: "请退出 \(names.joined(separator: "、")) 后重试。")
    }

    private var heldByAnotherAppNotice: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "lock")
                .foregroundStyle(Color.batteryMid)
                .font(.system(size: 13, weight: .semibold))
            VStack(alignment: .leading, spacing: 2) {
                Text("其他应用正在使用此鼠标").font(.system(size: 12, weight: .semibold))
                Text("请解除其他应用对鼠标的独占控制，MacBasilisk V3X 会自动重新连接。")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.batteryMid.opacity(0.12), in: RoundedRectangle(cornerRadius: 13))
    }

    // MARK: Profiles

    /// Quick-switch chips, shown when the Profiles row is expanded: a chip per saved profile
    /// (filled green when active) plus a "+" chip to save the current setup. Switching never
    /// needs a page navigation; only the rarely-needed rename/delete flow lives behind
    /// "管理配置…".
    private var profilesContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            if controller.profiles.isEmpty && !isAddingProfile {
                HStack(spacing: 8) {
                    Text("将当前设置保存为配置")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                    Spacer()
                    addProfileChip
                }
            } else {
                // Wraps to new rows — a plain HStack overflows the fixed-width popover
                // once a handful of profiles exist.
                FlowLayout(spacing: 6) {
                    ForEach(controller.profiles) { profileChip($0) }
                    if !isAddingProfile { addProfileChip }
                }
            }
            if isAddingProfile { addProfileField }
            if controller.profileApplyFailed {
                Text("鼠标无响应，无法应用设置。")
                    .font(.system(size: 10.5)).foregroundStyle(Color.batteryLow)
            }
            if !controller.profiles.isEmpty {
                Button("管理配置…") { page = .profiles }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.razerGreenText)
            }
        }
    }

    private func profileChip(_ profile: MouseProfile) -> some View {
        let active = profile.id == controller.activeProfileID
        return Button {
            // Local effect/color state follows via the activeProfileID onChange once the
            // apply actually succeeds — nothing optimistic here.
            controller.applyProfile(profile, remapper: remapper)
        } label: {
            Text(profile.name)
                .padding(.horizontal, 10)
                .frame(maxHeight: .infinity)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .font(.system(size: 10.5, weight: active ? .semibold : .regular))
        .foregroundStyle(active ? Color.onRazerGreen : Color.secondary)
        .frame(height: 24)
        .background(active ? Color.razerGreen : Color.primary.opacity(0.08), in: Capsule())
        .hoverHighlight(Capsule())
        .lineLimit(1)
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    /// Default name that never collides with an existing profile (count+1 repeats after
    /// deletions).
    private var suggestedProfileName: String {
        let names = Set(controller.profiles.map(\.name))
        var i = controller.profiles.count + 1
        while names.contains("配置 \(i)") { i += 1 }
        return "配置 \(i)"
    }

    private var addProfileChip: some View {
        Button {
            newProfileName = suggestedProfileName
            isAddingProfile = true
        } label: {
            // The circle is part of the label, so the whole of it takes the click, not just
            // the glyph a plain button would otherwise hit-test.
            Image(systemName: "plus").font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(Color.razerGreenText)
                .frame(width: 24, height: 24)
                .background(Color.razerGreen.opacity(0.12), in: Circle())
                .overlay(Circle().stroke(Color.razerGreen.opacity(0.55), lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        // dpi == 0 = the first settings read hasn't landed yet; a snapshot taken now
        // would save a profile that later applies as 100 DPI.
        .disabled(controller.dpi == 0)
        .help(controller.dpi == 0 ? "正在读取鼠标设置…" : "将当前设置保存为配置")
    }

    private var addProfileField: some View {
        HStack(spacing: 6) {
            TextField("配置名称", text: $newProfileName, onCommit: saveNewProfile)
                .textFieldStyle(.plain)
                .font(.system(size: 12.5))
                .padding(.horizontal, 8).padding(.vertical, 6)
                .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
            Button("保存", action: saveNewProfile)
                .buttonStyle(RazerProminentButtonStyle())
                .controlSize(.small)
                .disabled(newProfileName.trimmingCharacters(in: .whitespaces).isEmpty)
            Button("取消") { isAddingProfile = false }
                .buttonStyle(.plain)
                .font(.system(size: 11)).foregroundStyle(.secondary)
        }
        .transition(.opacity)
    }

    private func saveNewProfile() {
        let name = newProfileName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        controller.saveCurrentAsProfile(name: name, remapper: remapper)
        isAddingProfile = false
    }

    // MARK: Update notice

    private func updateCard(_ version: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "arrow.down.circle.fill")
                    .foregroundStyle(Color.razerGreenText)
                    .font(.system(size: 14, weight: .semibold))
                VStack(alignment: .leading, spacing: 1) {
                    Text("有可用更新").font(.system(size: 12, weight: .semibold))
                    Text("已发布 \(version)，当前版本为 \(appVersion)。")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                // No way out mid-install: dismissing wouldn't stop the swap, it would just
                // hide the only thing telling the user what's happening.
                if !updateChecker.isBusy {
                    Button {
                        updateChecker.dismiss(version)
                    } label: {
                        Image(systemName: "xmark").font(.system(size: 9, weight: .bold))
                            .frame(width: 16, height: 16)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.tertiary)
                    .help("跳过此版本")
                    .accessibilityLabel("跳过版本 \(version)")
                }
            }
            if let error = updateChecker.downloadError {
                Text(error).font(.system(size: 10.5)).foregroundStyle(Color.batteryLow)
            }
            // A row, not the notes. The main page is already at the height a menu bar
            // popover can use; the notes get their own page rather than competing with the
            // seven cards above them.
            if updateChecker.phase == .idle, !updateChecker.latestNotes.isEmpty {
                Button { page = .whatsNew } label: {
                    HStack(spacing: 6) {
                        Text("\(version) 更新内容").font(.system(size: 11, weight: .medium))
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold))
                    }
                    .foregroundStyle(Color.razerGreenText)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            switch updateChecker.phase {
            case .idle: updateActionButton
            case .downloading(let fraction): updateProgress(fraction)
            case .installing: updateBusyLabel("正在安装…")
            case .restarting: updateBusyLabel("正在重启…")
            case .needsRestart: updateNeedsRestart
            }
            // After a failed in-place install the manual route still works — offer it rather
            // than leaving "install it manually" as advice with no button attached.
            if updateChecker.downloadError != nil, !updateChecker.isBusy, updateChecker.canInstallInPlace {
                Button("改为下载 DMG") {
                    Task { await updateChecker.downloadAndOpenDMG() }
                }
                .buttonStyle(.plain)
                .font(.system(size: 11))
                .foregroundStyle(Color.razerGreenText)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.razerGreen.opacity(0.12), in: RoundedRectangle(cornerRadius: 13))
    }

    /// One click for the whole thing where that's possible; the old "fetch the DMG and let the
    /// user drag it across" wording where it isn't, so the button never promises a restart it
    /// can't deliver.
    private var updateActionButton: some View {
        Button {
            Task { await updateChecker.downloadAndInstall() }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: updateChecker.canInstallInPlace ? "arrow.triangle.2.circlepath" : "arrow.down.to.line")
                Text(updateChecker.canInstallInPlace ? "更新并重启" : "下载")
            }
            .font(.system(size: 11.5, weight: .medium))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
        }
        .buttonStyle(RazerProminentButtonStyle())
        .controlSize(.small)
    }

    /// The release notes, given the whole popover. Reached from the update card's one row.
    ///
    /// The empty fallback is unreachable today — the row that navigates here is gated on the
    /// same `latestNotes` — but it still renders the page rather than nothing, so a future
    /// call site can at worst produce a thin page with a working back button, never a blank
    /// dead end.
    private var whatsNewPage: some View {
        // Reached from either card, and they are about different releases: one waiting, one
        // already running. An update on offer wins, matching which card is showing.
        let pending = updateChecker.latestVersion
        return WhatsNewPage(version: pending ?? appVersion,
                            releases: pending != nil ? updateChecker.latestNotes
                                                     : updateChecker.installedNotes,
                            canInstallInPlace: updateChecker.canInstallInPlace,
                            // Nothing to install when the notes are about what's already
                            // running, so the page shows no button at all rather than one that
                            // would re-download the version you are reading about.
                            onBack: { page = .main },
                            onUpdate: pending == nil ? nil : {
                                page = .main
                                Task { await updateChecker.downloadAndInstall() }
                            })
            .frame(width: subPageWidth)
            .frame(maxWidth: .infinity)
    }

    /// Shown after the version changes, until dismissed.
    ///
    /// With automatic installs on there is no update card and never was one — this is the only
    /// place the app says a release happened. It is a row and a dismiss, because it is news
    /// rather than a decision.
    ///
    /// Takes no version: `justUpdatedTo` carries the *comparable* version, which is "0" for an
    /// unversioned dev build, and "Updated to 0" is not a sentence. It always describes the
    /// running build, so `appVersion` is both correct and the one worth showing.
    private var updatedCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Color.razerGreenText)
                    .font(.system(size: 14, weight: .semibold))
                VStack(alignment: .leading, spacing: 1) {
                    Text("已更新至 \(appVersion)").font(.system(size: 12, weight: .semibold))
                    Text("已是最新版本。")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Button {
                    updateChecker.dismissAnnouncement()
                } label: {
                    Image(systemName: "xmark").font(.system(size: 9, weight: .bold))
                        .frame(width: 16, height: 16)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.tertiary)
                .help("关闭")
                .accessibilityLabel("关闭")
            }
            if !updateChecker.installedNotes.isEmpty {
                Button { page = .whatsNew } label: {
                    HStack(spacing: 6) {
                        Text("\(appVersion) 更新内容").font(.system(size: 11, weight: .medium))
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold))
                    }
                    .foregroundStyle(Color.razerGreenText)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.razerGreen.opacity(0.12), in: RoundedRectangle(cornerRadius: 13))
    }

    private func updateProgress(_ real: Double) -> some View {
        PacedDownloadFraction(real: real, startedAt: updateChecker.downloadStartedAt) { fraction in
            VStack(alignment: .leading, spacing: 4) {
                ProgressView(value: fraction)
                    .progressViewStyle(.linear)
                    .tint(.razerGreen)
                Text("正在下载… \(Int(fraction * 100))%")
                    .font(.system(size: 10.5)).foregroundStyle(.secondary).monospacedDigit()
            }
        }
    }

    /// The update is on disk but the relaunch didn't take. Say so plainly and give the one
    /// action that finishes it — not the error-and-retry treatment a failed install gets.
    private var updateNeedsRestart: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("更新已安装，请退出并重新打开 MacBasilisk V3X。")
                .font(.system(size: 11)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("退出 MacBasilisk V3X") { NSApplication.shared.terminate(nil) }
                .buttonStyle(RazerProminentButtonStyle())
                .controlSize(.small)
                .font(.system(size: 11.5, weight: .medium))
        }
    }

    private func updateBusyLabel(_ text: String) -> some View {
        HStack(spacing: 6) {
            ProgressView().controlSize(.small)
            Text(text).font(.system(size: 11)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Battery hero

    private var batteryLevel: Double { Double(controller.batteryPercent ?? 0) / 100 }
    private var batteryColor: Color {
        // No reading yet (nil) is "unknown," not "critically low" — don't flash red before the
        // first successful poll completes.
        guard let pct = controller.batteryPercent else { return .secondary }
        return batteryLevelColor(forPercent: pct)
    }

    private var batteryCard: some View {
        card {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                batteryGauge
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(verbatim: controller.batteryPercent.map { "\($0)" } ?? "—")
                        .font(.system(size: 34, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(controller.batteryPercent ?? 100 < Battery.lowThresholdPercent ? Color.batteryLow : .primary)
                        .contentTransition(.numericText())
                    Text("%").font(.system(size: 17, weight: .medium)).foregroundStyle(.secondary)
                }
                Spacer()
                usageButton
                refreshButton
            }
            // State-coloured level bar.
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.1))
                    Capsule().fill(batteryColor)
                        // Candy cane in December, unless the colour is saying "getting low".
                        .holidayBarStripes((controller.batteryPercent ?? 0) >= Battery.midThresholdPercent)
                        .frame(width: max(6, geo.size.width * batteryLevel))
                        .animation(.easeInOut, value: batteryLevel)
                }
            }
            .frame(height: 6)
            // Offline and on screen, re-rendered every 30 s so the "· 2 min. ago" age keeps up:
            // nothing else republishes while the mouse is away. Otherwise no timer at all, so a
            // closed popover never wakes the app.
            if isShown && !controller.connected {
                // idle: only while the popover is shown with the mouse offline, every 30 s.
                TimelineView(.periodic(from: .now, by: 30)) { _ in batterySubtitleText }
            } else {
                batterySubtitleText
            }
            // With no mouse at all, `noMouseCard` below carries this button instead.
            if needsPermission && !noMouse {
                Button {
                    AppDelegate.openInputMonitoringSettings()
                } label: {
                    Label("允许输入监控…", systemImage: "lock.shield")
                        .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.borderless)
                .foregroundStyle(Color.razerGreenText)
            }
        }
        }
    }

    private var needsPermission: Bool {
        guard !controller.connected, let err = controller.lastError else { return false }
        return HIDDevice.errorLooksPermissionDenied(err)
    }

    /// Custom battery glyph whose fill is proportional to the exact charge level and
    /// coloured by state — so it visibly tracks the percentage (the SF Symbol only had 5 steps).
    private var batteryGauge: some View {
        let bodyW: CGFloat = 30, bodyH: CGFloat = 15, inset: CGFloat = 2.5
        let level = controller.batteryPercent == nil ? 0 : batteryLevel
        return HStack(spacing: 2) {
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(Color.secondary.opacity(0.55), lineWidth: 1.5)
                RoundedRectangle(cornerRadius: 2)
                    .fill(batteryColor)
                    .frame(width: max(2, (bodyW - inset * 2) * level), height: bodyH - inset * 2)
                    .padding(.leading, inset)
                    .animation(.easeInOut, value: level)
            }
            .frame(width: bodyW, height: bodyH)
            .overlay {
                if controller.charging {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 9, weight: .heavy))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.35), radius: 0.5)
                }
            }
            // Battery terminal nub.
            Capsule()
                .fill(Color.secondary.opacity(0.55))
                .frame(width: 2.5, height: 5.5)
        }
    }

    private var batterySubtitleText: some View {
        Text(batterySubtitle).font(.system(size: 11)).foregroundStyle(.secondary)
    }

    private var batterySubtitle: String {
        if !controller.connected {
            if let snapshot = controller.lastBatterySnapshot {
                let age = LastBatterySnapshot.relativeAgeFormatter.localizedString(for: snapshot.observedAt, relativeTo: Date())
                if snapshot.wasCharging { return "上次电量：\(snapshot.percent)% · 充电中 · \(age)" }
                if BasiliskBattery(rawValue: snapshot.productID) != nil { return "上次电量：\(snapshot.percent)% · \(age)" }
                if let estimate = snapshot.shortEstimateText {
                    return "\(ChineseDisplay.duration(estimate)) · \(age)"
                }
                return "上次电量：\(snapshot.percent)% · \(age) · 暂无估算"
            }
            switch controller.bluetoothMouse {
            case .needsModeSwitch: return "蓝牙连接，请改用 2.4 GHz 或 USB-C"
            case .connecting: return "正在连接蓝牙…"
            case .accessDenied: return "需要蓝牙权限"
            case nil: break
            }
            if needsPermission { return "需要输入监控权限" }
            return "连接已断开，请唤醒鼠标并刷新"
        }
        if controller.charging { return "充电中" }
        if let projection = controller.basiliskProjection {
            return "AA 电池 · 剩余" + projection.remainingLabel + "（粗估）"
        }
        if let rating = controller.basiliskBattery { return rating.subtitle }
        if let est = controller.timeEstimate { return ChineseDisplay.duration(est) }
        if controller.batteryPercent != nil { return "正在估算剩余时间…" }
        return "正在读取电量…"
    }

    /// The refresh button and ⌘R: the mouse, and the charge of any accessory with a battery.
    private func refreshDevices() {
        controller.refreshAll()
        accessories.refreshBatteries()
    }

    private var usageButton: some View {
        Button { page = .usage } label: {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 13, weight: .medium))
                .frame(width: 16, height: 16)
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.secondary)
        .help("查看电量使用记录")
        .accessibilityLabel("电量使用记录")
    }

    private var refreshButton: some View {
        Button {
            refreshDevices()
        } label: {
            ZStack {
                if controller.isRefreshing {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "arrow.clockwise").font(.system(size: 13, weight: .medium))
                }
            }
            .frame(width: 16, height: 16)
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.secondary)
        .help(controller.supportsPollRate ? "刷新电量、DPI 和回报率（⌘R）" : "刷新电量和 DPI（⌘R）")
        .accessibilityLabel("刷新")
        .disabled(controller.isRefreshing)
    }

    private var dpiCard: some View {
        card {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                sectionLabel("鼠标灵敏度", "scope")
                Spacer()
                if controller.supportsDpiStageEditing { editStagesButton }
                if controller.isBasiliskX && controller.supportsFreeDPI {
                    TextField(String(Int(dpiValue)),text:$manualDPI).frame(width:66).multilineTextAlignment(.trailing)
                        .onSubmit { if let n = Int(manualDPI) { adjustBasilisk(n) } else { manualDPI = "" } }
                    Text("DPI").font(.caption)
                } else { Text(verbatim: "\(Int(dpiValue))").monospacedDigit() }
            }
            if controller.supportsFreeDPI {
                HStack {
                if controller.isBasiliskX { Button { adjustBasilisk(Int(dpiValue)-50) } label: { Image(systemName:"minus") }.buttonStyle(.plain) }
                Slider(value: $dpiValue, in: 100...Double(controller.deviceMaxDPI), step: 50) { editing in
                    if !editing { commitDPI(dpiValue) }
                }
                .tint(.razerGreen)
                .controlSize(.small)
                .holidaySliderStripes((dpiValue - 100) / max(1, Double(controller.deviceMaxDPI) - 100))
                .scrollAdjusts($dpiValue, in: 100...Double(controller.deviceMaxDPI), snap: 50, onCommit: commitDPI)
                if controller.isBasiliskX { Button { adjustBasilisk(Int(dpiValue)+50) } label: { Image(systemName:"plus") }.buttonStyle(.plain) }
                }
            }
            if controller.isBasiliskX && controller.deviceIsBluetooth && controller.supportsDPIWrites && !inStageEditMode {
                Text("蓝牙模式下点击切换档位，点“编辑”可修改每档数值。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if controller.isBasiliskX, let index = editingDpiStage, controller.dpiStages.indices.contains(index) {
                let range = Self.stageRange(stages: controller.dpiStages, index: index, maxDPI: controller.deviceMaxDPI)
                let low = ((range.lowerBound + 49) / 50) * 50
                let high = (range.upperBound / 50) * 50
                if high > low {
                    let original = controller.dpiStages[index]
                    HStack {
                        Slider(value: Binding(get: { Double(min(high,max(low,Int(dpiStageDraft) ?? original))) },
                                              set: { dpiStageDraft = String(Int($0)) }),
                               in: Double(low)...Double(high),step:50).tint(.razerGreen)
                        Button("保存") { commitDpiStage(index:index) }
                    }
                }
            }
            HStack(spacing: 6) {
                ForEach(Array(displayedStages.enumerated()), id: \.offset) { index, value in
                    dpiChip(value, index: index)
                }
                if controller.supportsFreeDPI && !inStageEditMode && !controller.isBasiliskX { customChip }
            }
            // Edit mode frames the stage row in green, so it's clear the chips edit now.
            .padding(inStageEditMode ? 5 : 0)
            .background {
                if inStageEditMode {
                    RoundedRectangle(cornerRadius: 9)
                        .fill(Color.razerGreen.opacity(0.08))
                        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Color.razerGreen, lineWidth: 1.5))
                }
            }
            // Errors first: a write the mouse didn't keep must show even in Edit mode.
            if !controller.supportsDPIWrites {
                // A disabled chip shows no tooltip, so the reason is spelled out here.
                // With its DPI button in MacRazer's hands, a short press does another action
                // (`DpiDriverModeNeed.stagesLocked`), so the button isn't named.
                Text(controller.dpiStagesReadOnly && controller.dpiDriverMode == .engaged
                     ? "暂不支持通过蓝牙修改此鼠标的 DPI 档位。"
                     : controller.dpiStagesReadOnly
                     ? "请用鼠标上的 DPI 键切换档位。暂不支持通过蓝牙修改。"
                     : "请用鼠标上的 DPI 键切换档位。蓝牙修改功能未经测试。")
                    .font(.system(size: 10.5)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let dpiStageError {
                Text(dpiStageError).font(.system(size: 10.5)).foregroundStyle(Color.batteryLow)
            } else if let error = controller.dpiStagesError {
                Text(error).font(.system(size: 10.5)).foregroundStyle(Color.batteryLow)
            } else if inStageEditMode || editingDpiStage != nil {
                Text(editingDpiStage.map { stageRangeHint(index: $0) }
                     ?? "点击档位修改 DPI，按回车保存。")
                    .font(.system(size: 10.5)).foregroundStyle(.secondary)
            }
        }
        // Esc can close the popover before the field sees it: leave nothing half-edited for
        // the next time it opens.
        .onDisappear { cancelDpiStageEdit(); editingDpiStages = false }
        .onChangeCompat(of: controller.isUpdatingDpiStages) { _, updating in
            if !updating { openPendingDpiStageEdit() }
        }
        }
    }

    /// Turns the DPI card's Edit mode on and off. Shown only where stages can be written.
    private var editStagesButton: some View {
        Button {
            guard editingDpiStages else { return editingDpiStages = true }
            // Done keeps a changed field: save it, and stay in Edit mode if it's out of range.
            if let open = editingDpiStage, dpiStageDraft != dpiStageOriginal {
                commitDpiStage(index: open)
                guard editingDpiStage == nil else { return }
            }
            cancelDpiStageEdit()
            editingDpiStages = false
        } label: {
            Label(editingDpiStages ? "完成" : "编辑", systemImage: editingDpiStages ? "checkmark" : "pencil")
                .font(.system(size: 10.5, weight: .medium))
        }
        .buttonStyle(.borderless)
        .foregroundStyle(Color.razerGreenText)
        .help(editingDpiStages ? "结束编辑 DPI 档位" : "修改各档位的 DPI")
        .disabled(controller.isUpdatingDpiStages)
    }

    /// The values a stage may take: above the stage before it and below the stage after it,
    /// 50 apart like the slider, within the mouse's range. A stage hemmed in by neighbours
    /// closer than that can only keep the value it has.
    nonisolated static func stageRange(stages: [Int], index: Int, maxDPI: Int) -> ClosedRange<Int> {
        guard stages.indices.contains(index) else { return 100...maxDPI }
        let value = stages[index]
        // A neighbour only bounds the stage when the table is in order around it: a table set
        // elsewhere in another order would otherwise lock the stage to its own value.
        let before = index > 0 ? stages[index - 1] : nil
        let after = index < stages.count - 1 ? stages[index + 1] : nil
        let low = before.flatMap { $0 < value ? $0 + 50 : nil } ?? 100
        let high = after.flatMap { $0 > value ? $0 - 50 : nil } ?? maxDPI
        return low <= high ? low...high : value...value
    }

    /// Keeps a typed stage value to digits, at most as many as the mouse's max DPI has.
    nonisolated static func digitsOnly(_ text: String, maxDPI: Int) -> String {
        String(text.filter(\.isASCII).filter(\.isNumber).prefix(String(maxDPI).count))
    }

    private func stageRangeHint(index: Int) -> String {
        let range = Self.stageRange(stages: controller.dpiStages, index: index, maxDPI: controller.deviceMaxDPI)
        guard range.lowerBound < range.upperBound else {
            return "第 \(index + 1) 档没有调整空间，请先修改相邻档位。"
        }
        return "第 \(index + 1) 档范围为 \(range.lowerBound)–\(range.upperBound)。回车保存，Esc 取消。"
    }

    /// A fixed-preset DPI chip.
    private func dpiChip(_ value: Int, index: Int) -> some View {
        let activeStageIndex = controller.activeDpiStage.flatMap { stage in
            displayedStages.indices.contains(stage) && displayedStages[stage] == Int(dpiValue) ? stage : nil
        }
        let active = activeStageIndex.map { $0 == index } ?? (Int(dpiValue) == value)
        let accent = DPIStageAccent.forStage(at: index)
        let editing = editingDpiStage == index
        return Group {
            if editing {
                TextField("DPI", text: $dpiStageDraft)
                    .textFieldStyle(.plain)
                    .multilineTextAlignment(.center)
                    .monospacedDigit()
                    .focused($dpiStageFieldFocused)
                    .onChangeCompat(of: dpiStageDraft) { _, text in
                        let digits = Self.digitsOnly(text, maxDPI: controller.deviceMaxDPI)
                        if digits != text { dpiStageDraft = digits }
                        dpiStageError = nil
                    }
                    .onSubmit { commitDpiStage(index: index) }
                    .onExitCommand { cancelDpiStageEdit() }
                    .onAppear { dpiStageFieldFocused = true }
            } else {
                Button {
                    if inStageEditMode { return beginDpiStageEdit(index: index, value: value) }
                    dpiValue = Double(value)
                    controller.selectDPIStage(index, value: value)
                } label: {
                    // Fill the chip so the whole hover-highlighted area is clickable.
                    Text(verbatim: "\(value)")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .buttonStyle(.plain)
        .font(.system(size: 10.5, weight: active ? .semibold : .regular).monospacedDigit())
        // The active stage is a solid fill like every other selected chip; the rest keep the
        // neutral chip and readable secondary text, with the stage hue only as an outline.
        .foregroundStyle(active ? (controller.isBasiliskX ? Color.black : accent.onColor) : Color.primary)
        .frame(maxWidth: .infinity)
        .frame(height: ChipMetrics.height)
        .background(active ? (controller.isBasiliskX ? Color(red:0.67,green:1,blue:0.54) : accent.color) : Color.primary.opacity(0.07),
                    in: RoundedRectangle(cornerRadius: 6))
        .overlay {
            if inStageEditMode {
                // Edit mode: a dashed outline on every chip says each one opens an editor.
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(editing ? Color.razerGreen : accent.color,
                                  style: StrokeStyle(lineWidth: editing ? 2 : 1.5, dash: editing ? [] : [4, 2]))
            } else if !active && !controller.isBasiliskX {
                RoundedRectangle(cornerRadius: 6).strokeBorder(accent.color.opacity(0.7), lineWidth: 1)
            }
        }
        .hoverHighlight(RoundedRectangle(cornerRadius: 6))
        .contextMenu {
            if controller.supportsDpiStageEditing {
                Button("编辑 DPI") { beginDpiStageEdit(index: index, value: value) }
            }
        }
        .help(inStageEditMode ? "第 \(index + 1) 档 · 点击修改 DPI"
              : controller.supportsDpiStageEditing ? "第 \(index + 1) 档 · 右键或点击“编辑”修改"
              : controller.hasDpiStageTable ? "第 \(index + 1) 档" : "设为 \(value) DPI")
        .accessibilityLabel(editing ? "第 \(index + 1) 档 DPI"
                            : !controller.hasDpiStageTable ? "\(value) DPI" : DPIStageAccent.accessibilityLabel(
            value: value, stageIndex: index))
        .accessibilityAddTraits(active ? .isSelected : [])
        // In Edit mode another chip stays clickable while a field is open: it moves the editor.
        .disabled(controller.isUpdatingDpiStages || !controller.supportsDPIWrites
                  || (editingDpiStage != nil && !editing && !inStageEditMode))
    }

    private func beginDpiStageEdit(index: Int, value: Int) {
        guard controller.supportsDpiStageEditing, !controller.isUpdatingDpiStages else { return }
        if let open = editingDpiStage, open != index, dpiStageDraft != dpiStageOriginal {
            // The open field was changed: save it first, then open this one when that's done.
            commitDpiStage(index: open)
            guard editingDpiStage == nil else { return } // out of range: stay on it
            if controller.isUpdatingDpiStages { pendingDpiStageEdit = index; return }
        }
        dpiStageError = nil
        dpiStageDraft = String(value)
        dpiStageOriginal = dpiStageDraft
        editingDpiStage = index
        dpiStageFieldFocused = true
    }

    /// Opens the editor a click asked for while the previous stage was saving.
    private func openPendingDpiStageEdit() {
        guard let index = pendingDpiStageEdit, !controller.isUpdatingDpiStages else { return }
        pendingDpiStageEdit = nil
        guard inStageEditMode, displayedStages.indices.contains(index) else { return }
        beginDpiStageEdit(index: index, value: displayedStages[index])
    }

    private func cancelDpiStageEdit() {
        pendingDpiStageEdit = nil
        editingDpiStage = nil
        dpiStageFieldFocused = false
        dpiStageError = nil
    }

    private func commitDpiStage(index: Int) {
        guard editingDpiStage == index else { return }
        let range = Self.stageRange(stages: controller.dpiStages, index: index, maxDPI: controller.deviceMaxDPI)
        guard let value = Int(dpiStageDraft), range.contains(value) else {
            // Keep the field open so the number can be fixed, with the range that fits.
            dpiStageError = range.lowerBound < range.upperBound
                ? "第 \(index + 1) 档必须介于 \(range.lowerBound) 和 \(range.upperBound) 之间。"
                : "第 \(index + 1) 档没有调整空间，请先修改相邻档位。"
            return
        }
        defer { editingDpiStage = nil; dpiStageFieldFocused = false }
        guard controller.dpiStages.indices.contains(index), controller.dpiStages[index] != value else { return }
        dpiStageError = nil
        controller.setDPIStageValue(value, at: index)
    }

    @State private var sleepTimeoutValue: Double = 300
    @State private var lowBatteryThresholdValue: Double = 15

    private var lowBatteryRange: ClosedRange<Double> {
        Double(RazerCommands.lowBatteryThresholdRange.lowerBound)...Double(RazerCommands.lowBatteryThresholdRange.upperBound)
    }

    /// The sleep timer: the Bluetooth one on the Basilisk, or the USB idle time
    /// (`RazerDeviceInfo.supportsIdleTime`).
    private var showsSleepTimer: Bool { supportsBasiliskBluetooth || controller.supportsIdleTime }

    /// The Power Management row's expanded content: the sleep timer and the low battery level,
    /// each only where the mouse has it.
    private var powerManagementContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            if showsSleepTimer { sleepTimerControls }
            if controller.supportsLowBatteryThreshold { lowBatteryControls }
        }
    }

    /// A caption over each group, but only where there are two of them to tell apart.
    @ViewBuilder private func powerCaption(_ text: String) -> some View {
        if showsSleepTimer && controller.supportsLowBatteryThreshold {
            Text(text).font(.system(size: 10.5)).foregroundStyle(.secondary)
        }
    }

    private var sleepTimerControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            powerCaption("休眠时间")
            HStack(spacing: 6) {
                Image(systemName: "moon.fill").font(.system(size: 10)).foregroundStyle(.secondary)
                Slider(value: $sleepTimeoutValue, in: 60...900, step: 15) { editing in
                    if !editing { controller.setSleepTimeout(Int(sleepTimeoutValue)) }
                }
                .tint(.razerGreen)
                .controlSize(.small)
                .holidaySliderStripes((sleepTimeoutValue - 60) / 840)
                .scrollAdjusts($sleepTimeoutValue, in: 60...900, snap: 15) { controller.setSleepTimeout(Int($0)) }
            }
            .disabled(controller.sleepTimeout == nil)
            ChipPicker(label: "休眠时间", values: [60, 120, 300, 600, 900],
                       // The slider's value, so the row agrees with itself; nothing before the
                       // mouse has reported one.
                       selection: RazerCommands.chipSelection(held: controller.sleepTimeout,
                                                              sliderValue: sleepTimeoutValue,
                                                              in: RazerCommands.idleTimeRange),
                       title: { formatSleepTimeout($0, compact: true) },
                       spokenTitle: { "闲置 \(formatSleepTimeout($0)) 后休眠" }) { value in
                sleepTimeoutValue = Double(value)
                controller.setSleepTimeout(value)
            }
            .disabled(controller.sleepTimeout == nil)
            if let error = controller.sleepTimeoutError {
                Text(error).font(.system(size: 10.5)).foregroundStyle(Color.batteryLow)
            }
        }
    }

    /// The charge at which the mouse flags a low battery. A slider and chips like the sleep
    /// timer, over the 5% to 25% OpenRazer's driver takes.
    private var lowBatteryControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            powerCaption("低电量阈值")
            HStack(spacing: 6) {
                Image(systemName: "battery.25").font(.system(size: 10)).foregroundStyle(.secondary)
                Slider(value: $lowBatteryThresholdValue, in: lowBatteryRange, step: 1) { editing in
                    if !editing { controller.setLowBatteryThreshold(Int(lowBatteryThresholdValue)) }
                }
                .tint(.razerGreen)
                .controlSize(.small)
                .holidaySliderStripes((lowBatteryThresholdValue - lowBatteryRange.lowerBound)
                                      / (lowBatteryRange.upperBound - lowBatteryRange.lowerBound))
                .scrollAdjusts($lowBatteryThresholdValue, in: lowBatteryRange, snap: 1) {
                    controller.setLowBatteryThreshold(Int($0))
                }
            }
            .disabled(controller.lowBatteryThreshold == nil)
            ChipPicker(label: "低电量阈值", values: [5, 10, 15, 20, 25],
                       selection: RazerCommands.chipSelection(held: controller.lowBatteryThreshold,
                                                              sliderValue: lowBatteryThresholdValue,
                                                              in: RazerCommands.lowBatteryThresholdRange),
                       title: { "\($0)%" },
                       spokenTitle: { "电量低至 \($0)% 时提醒" }) { value in
                lowBatteryThresholdValue = Double(value)
                controller.setLowBatteryThreshold(value)
            }
            .disabled(controller.lowBatteryThreshold == nil)
            .help("鼠标在电量降至此值时发出低电量提示。")
            if let error = controller.lowBatteryThresholdError {
                Text(error).font(.system(size: 10.5)).foregroundStyle(Color.batteryLow)
            }
        }
    }

    /// Nothing to show until the mouse has reported its value: the slider's starting position
    /// is a placeholder, not the mouse's setting.
    ///
    /// A failed write turns the value red (see the row) rather than replacing it: the mouse's
    /// last confirmed timeout is still the useful thing to show, and the error itself is in
    /// the expanded controls.
    private var sleepTimeoutSummary: String {
        guard let held = controller.sleepTimeout else { return "…" }
        // A value past the slider's span is shown as the mouse holds it, like the low battery one.
        return formatSleepTimeout(RazerCommands.idleTimeRange.contains(held) ? Int(sleepTimeoutValue) : held)
    }

    /// A value the mouse holds past what the slider spans (Razer's own software may set one)
    /// is shown as it is, not pinned to the slider's end.
    private var lowBatteryThresholdSummary: String {
        guard let held = controller.lowBatteryThreshold else { return "…" }
        return "\(RazerCommands.lowBatteryThresholdRange.contains(held) ? Int(lowBatteryThresholdValue) : held)%"
    }

    /// The Power Management row's value: whichever of the two the mouse has, or both.
    private var powerSummary: String {
        var parts: [String] = []
        if showsSleepTimer { parts.append(sleepTimeoutSummary) }
        if controller.supportsLowBatteryThreshold { parts.append(lowBatteryThresholdSummary) }
        return parts.joined(separator: " · ")
    }

    /// "5 min" or "4 min 45 s", the way System Settings words its sleep timers, instead of
    /// "5m 00s". `compact` is for the preset chips, five to a row: "5m".
    private func formatSleepTimeout(_ seconds: Int, compact: Bool = false) -> String {
        let minutes = seconds / 60, rest = seconds % 60
        if minutes == 0 { return compact ? "\(rest)秒" : "\(rest) 秒" }
        if compact { return rest == 0 ? "\(minutes)分" : "\(minutes)分\(rest)秒" }
        return rest == 0 ? "\(minutes) 分钟" : "\(minutes) 分 \(rest) 秒"
    }

    /// The custom DPI chip — shows the saved manual value, green outline to mark it as the
    /// custom slot, filled green when the current DPI is a custom (non-preset) value.
    private var customChip: some View {
        let active = !displayedStages.contains(Int(dpiValue))
        return Button {
            dpiValue = Double(customDPI)
            controller.setDPI(customDPI)
        } label: {
            Text(verbatim: "\(active ? Int(dpiValue) : customDPI)")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .font(.system(size: 10.5, weight: active ? .semibold : .regular).monospacedDigit())
        .foregroundStyle(active ? Color.onRazerGreen : Color.razerGreenText)
        .frame(maxWidth: .infinity)
        .frame(height: ChipMetrics.height)
        .background(active ? Color.razerGreen : Color.razerGreen.opacity(0.12),
                    in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6)
            .stroke(active ? Color.clear : Color.razerGreen.opacity(0.55), lineWidth: 1))
        .hoverHighlight(RoundedRectangle(cornerRadius: 6))
        .help("拖动滑块设置自定义 DPI。")
        .accessibilityLabel("自定义，\(active ? Int(dpiValue) : customDPI) DPI")
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    /// The Polling rate row's expanded content; the row itself shows the current rate.
    private var pollContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("鼠标每秒向电脑报告位置的次数。数值越高，响应越快，也更耗电。").font(.caption).foregroundStyle(.secondary)
            ChipPicker(label: "回报率", values: pollRates, selection: displayedPollRate,
                       title: Self.pollChipTitle, spokenTitle: { "\($0) Hz" }) { controller.setPollRate($0) }

            if let tip = pollRateTip(displayedPollRate) {
                Text(tip)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if showsPollRateBatteryHint {
                Label("1000 Hz 最耗电，日常使用时 "
                      + "500 Hz 的手感与它接近。", systemImage: "leaf")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
        }
    }

    /// The mouse reports 0 when it hasn't answered yet; the card shows that as 1000, the
    /// firmware default, and so does everything that reads it here.
    private var displayedPollRate: Int { controller.pollRate == 0 ? 1000 : controller.pollRate }

    /// A chip's text: "8K" for 8000 Hz and up from 2000, so seven chips still fit the row.
    nonisolated static func pollChipTitle(_ hz: Int) -> String {
        hz >= 2000 && hz % 1000 == 0 ? "\(hz / 1000)K" : "\(hz)"
    }

    /// What the selected rate is good for. The battery trade-off is only mentioned for a
    /// mouse that has one: on a wired mouse it's a promise about nothing.
    private func pollRateTip(_ hz: Int) -> String? {
        let battery = controller.deviceHasBattery
        switch hz {
        case 2000, 4000, 8000:
            return battery ? "超高回报率响应最快，适合高刷新率屏幕。"
                             + "耗电更快，处理器占用更高。"
                           : "超高回报率响应最快，适合高刷新率屏幕，处理器占用更高。"
        case 1000: return "响应快速流畅，适合游戏。"
        case 250: return battery ? "省电且比 125 Hz 更流畅。"
                                 : "流畅度介于 125 Hz 与 500 Hz 之间。"
        case 500: return battery ? "日常使用流畅且省电。"
                                 : "适合日常使用。"
        case 125: return battery ? "续航最长，指针可能不够流畅，"
                                    + "在高刷新率屏幕上尤为明显。"
                                 : "指针可能不够流畅，"
                                    + "在高刷新率屏幕上尤为明显。"
        default: return nil
        }
    }

    /// Same conditions as the lighting hint: a battery mouse, not charging. Reads the raw
    /// `controller.pollRate`, not `displayedPollRate`: 0 means the rate hasn't been read yet,
    /// and advising a switch to 500 Hz on a mouse that may already be there reads as broken.
    private var showsPollRateBatteryHint: Bool {
        controller.deviceHasBattery && !controller.charging && controller.pollRate == 1000
    }

    /// The Lighting row's expanded content; the row itself shows the effect and brightness.
    private var lightingContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            if controller.lightHasBrightness {
                let lights = controller.separateLights
                HStack(spacing: 8) {
                    BrightnessSlider(value: $brightnessValue) { percent in
                        // Let go where it was: a click on the knob shouldn't level the lights.
                        // Moved back there while another level is on its way, it has to be sent.
                        if lights.differ, percent == controller.brightness, !brightnessWaiting { return }
                        brightnessWaiting = percent != controller.brightness
                        controller.setBrightness(percent)
                    }
                    if !lights.isEmpty {
                        SeparateLightsButton(differ: lights.differ) { page = .lights }
                    }
                }
                if lights.differ {
                    Text("各区域亮度不同，拖动滑块可统一亮度。")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            // Bound straight to the controller: setEffect publishes only on a successful
            // device write, so a failed change snaps the picker back by itself — no local
            // state, no suppression flags.
            if controller.supportsLightingEffects {
                ChipPicker(label: "灯光效果", values: controller.availableEffects,
                           selection: controller.effect, title: { $0.displayName }) { controller.setEffect($0) }
                if controller.effect == .wave {
                    WaveSpeedSlider(value: $waveSpeedValue) { controller.setWaveSpeed(WaveSpeed.byte(fromFraction: $0)) }
                        .transition(.opacity)
                }
            }

            if controller.lightHasFixedColor {
                Text("此鼠标的灯光颜色固定，仅可调整亮度。")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else if controller.effect.usesColor || !controller.supportsLightingEffects {
                HStack(spacing: 7) {
                    ForEach(lightingSwatches.indices, id: \.self) { i in
                        let sw = lightingSwatches[i]
                        SwatchButton(color: sw.color, name: sw.name, selected: sw.color.rgb == color.rgb) {
                            controller.setColor(sw.color.rgb)
                        }
                    }
                    CustomColorWell {
                        colorTarget = .mouse
                        page = .color
                    }
                    Spacer(minLength: 0)
                }
                .transition(.opacity)
            }

            if showsLightingBatteryHint {
                Label("亮度越高越耗电。调至 \(Battery.lightingHintBrightnessPercent)% "
                      + "或更低可延长续航。", systemImage: "leaf")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
        }
    }

    /// What the collapsed Lighting row says: the effect and brightness, or just the brightness
    /// where effects can't be read (Bluetooth), or "关闭". "混合" stands in for the brightness
    /// while the lights differ, except during a drag, which is about to level them.
    private var lightingSummary: String {
        // 0% draws nothing whatever the effect, the same rule `showsLightingBatteryHint` uses.
        if Int(brightnessValue) == 0 { return "关闭" }
        let mixed = controller.separateLights.differ && Int(brightnessValue) == controller.brightness
        let level = mixed ? "混合" : "\(Int(brightnessValue))%"
        if !controller.supportsLightingEffects { return level }
        if controller.effect == .off { return "关闭" }
        if !controller.lightHasBrightness { return controller.effect.displayName }
        return "\(controller.effect.displayName) · \(level)"
    }

    /// Reads the local slider value, not `controller.brightness`, so the hint tracks the
    /// thumb while it's dragged rather than appearing only after the write lands. Skipped
    /// while charging (the drain doesn't matter then) and with lighting off (0% or `.off`
    /// both mean the LEDs draw nothing, whatever the slider says).
    private var showsLightingBatteryHint: Bool {
        // Bluetooth can't set or read an effect, only a colour, so `effect` there is left
        // over from USB and says nothing about whether the lights are on.
        controller.deviceHasBattery && !controller.charging && controller.lightHasBrightness
            && (controller.effect != .off || !controller.supportsLightingEffects)
            && Int(brightnessValue) > Battery.lightingHintBrightnessPercent
    }

    // MARK: Accessories

    /// Razer keyboards and mousepads plugged in next to the mouse, a card each. Not tied to
    /// the mouse: they show, and work, with the mouse asleep or unplugged.
    ///
    /// The cards sit in a recessed tray, a shade darker than the popover with a hairline
    /// edge, so they read as a group of their own rather than more of the mouse's cards.
    @ViewBuilder private var accessoriesSection: some View {
        let devices = accessories.available
        if !devices.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Text("其他雷蛇设备")
                        .font(.system(size: 10.5, weight: .semibold))
                        .textCase(.uppercase)
                        .foregroundStyle(.secondary)
                    Text("\(devices.count)")
                        .font(.system(size: 10, weight: .semibold)).monospacedDigit()
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .background(Color.primary.opacity(0.10), in: Capsule())
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 4)
                .padding(.top, 2)
                .accessibilityElement(children: .combine)
                ForEach(devices) { accessory in
                    // Not a one-colour light: there'd be a colour to follow that nobody can set.
                    AccessoryCard(accessory: accessory, hasMouse: !noMouse && !controller.lightHasFixedColor,
                                  mouseGlow: mouseGlow,
                                  // A lone accessory starts open: there's nothing else to see.
                                  startsOpen: devices.count == 1,
                                  onTest: { onTestAccessory(accessory) }) {
                        colorTarget = .accessory(accessory.id)
                        accessoryColor = accessory.lighting.color.swiftUIColor
                        page = .color
                    }
                }
            }
            .padding(8)
            .background(Color.black.opacity(colorScheme == .dark ? 0.28 : 0.06),
                        in: RoundedRectangle(cornerRadius: 15))
            .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(Color.primary.opacity(0.10), lineWidth: 1))
        }
    }

    /// What the mouse's light shows, for an accessory following it. Over Bluetooth the
    /// effect can't be set, so it's the colour.
    private var mouseGlow: AccessoryIcon.Glow {
        Int(brightnessValue) == 0 ? .unlit : lightGlow
    }

    /// The same whatever the brightness, for the Lights page, which draws each light at its own.
    private var lightGlow: AccessoryIcon.Glow {
        if !controller.supportsLightingEffects { return .color(controller.lightingColor.swiftUIColor) }
        return AccessoryIcon.Glow(effect: controller.effect, color: controller.lightingColor.swiftUIColor)
    }

    // MARK: Grouped settings

    /// The settings below DPI, each a compact card of its own, the way Control Center lists
    /// its modules. A row shows its current value; the settings rows expand in place to
    /// their controls, each independently of the others, and Buttons opens its page. Which
    /// sections are open is remembered across showings.
    private enum DisclosureSection: String, CaseIterable { case polling, lighting, power, profiles }
    private enum GroupRow: Hashable { case section(DisclosureSection), buttons }
    /// The open sections, comma-separated: `@AppStorage` can't hold a set.
    @AppStorage("popoverExpandedSections") private var expandedSectionsRaw = ""
    private var expandedSections: Set<DisclosureSection> {
        Set(expandedSectionsRaw.split(separator: ",").compactMap { DisclosureSection(rawValue: String($0)) })
    }

    private func toggle(_ section: DisclosureSection) {
        var open = expandedSections
        if open.contains(section) { open.remove(section) } else { open.insert(section) }
        // Written in declaration order so the stored string is stable.
        expandedSectionsRaw = DisclosureSection.allCases.filter { open.contains($0) }.map(\.rawValue).joined(separator: ",")
    }

    /// Rows in display order, skipping what this mouse can't do. Profiles come last: they
    /// bundle the rows above them (plus remaps) into presets.
    private var groupRows: [GroupRow] {
        var rows: [GroupRow] = []
        if controller.supportsPollRate { rows.append(.section(.polling)) }
        if controller.deviceHasLighting { rows.append(.section(.lighting)) } // none on e.g. the Atheris
        if showsSleepTimer || controller.supportsLowBatteryThreshold { rows.append(.section(.power)) }
        rows.append(.buttons)
        if controller.supportsProfiles { rows.append(.section(.profiles)) }
        return rows
    }

    private var settingsGroup: some View {
        let rows = groupRows
        // Same 10 pt rhythm as the cards above, so each section reads as its own card.
        return VStack(spacing: 0) {
            if controller.isBasiliskX && controller.deviceIsBluetooth {
                HStack { Label("响应速度（回报率）",systemImage:"timer"); Spacer(); Text("蓝牙 · 不可调").foregroundStyle(.secondary) }
                    .font(.system(size:12)).padding(13).help("回报率是每秒报告位置的次数。使用 2.4 GHz 接收器可调节。")
                Divider()
            }
            // Keyed by row, not position, so a row appearing or vanishing (another mouse, the
            // poll rate turning out to be supported) doesn't shift the others' identity.
            ForEach(rows, id: \.self) { row in
                // Each row is its own card, open or closed, rather than one card split by
                // separators: an open section's controls stay clearly inside their row.
                Group {
                    switch row {
                    case .section(.polling):
                        disclosureRow(.polling, title: "响应速度（回报率）", symbol: "timer", tint: .blue,
                                      value: "\(displayedPollRate) Hz") { pollContent }
                    case .section(.lighting):
                        disclosureRow(.lighting, title: "灯光", symbol: "light.max", tint: .orange,
                                      value: lightingSummary) { lightingContent }
                    case .section(.power):
                        disclosureRow(.power, title: "电源管理", symbol: "moon.zzz", tint: .indigo,
                                      value: powerSummary,
                                      valueColor: controller.sleepTimeoutError == nil
                                          && controller.lowBatteryThresholdError == nil ? .secondary : .batteryLow) {
                            powerManagementContent
                        }
                    case .section(.profiles):
                        disclosureRow(.profiles, title: "配置方案", symbol: CompatSymbol.profiles,
                                      tint: .purple, value: profilesSummary,
                                      valueColor: controller.profileApplyFailed ? .batteryLow : .secondary) {
                            profilesContent
                        }
                    case .buttons:
                        Button { if controller.isBasiliskX, let onOpenMapping { onOpenMapping() } else { page = .buttons } } label: {
                            groupRowLabel(title: "自定义按键", symbol: "keyboard", tint: .razerGreenText,
                                          value: buttonsSummary,
                                          valueColor: buttonsNeedAccess ? .batteryMid : .secondary,
                                          expanded: false)
                        }
                        .buttonStyle(.plain)
                        .disabled(!controller.connected)
                        .accessibilityLabel("配置按键")
                        .accessibilityValue(buttonsSummary)
                    }
                }
                .frame(maxWidth: .infinity)
                .holidayPeekSpot(.popover)
                if row != rows.last { Divider().padding(.leading,12) }
            }
        }.padding(.vertical,4).background(Color.primary.opacity(0.06),in:RoundedRectangle(cornerRadius:19))
    }

    private func disclosureRow<Content: View>(_ section: DisclosureSection, title: String, symbol: String,
                                              tint: Color, value: String, valueColor: Color = .secondary,
                                              @ViewBuilder content: () -> Content) -> some View {
        let expanded = expandedSections.contains(section)
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { toggle(section) }
            } label: {
                groupRowLabel(title: title, symbol: symbol, tint: tint, value: value,
                              valueColor: valueColor, expanded: expanded)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
            .accessibilityValue(value)
            .accessibilityHint(expanded ? "收起\(title)设置" : "展开\(title)设置")
            if expanded {
                content()
                    .disabled(!controller.connected)
                    .padding(.horizontal, 12)
                    // Clear of the header, so a still-highlighted header doesn't sit right on
                    // top of the controls it opened.
                    .padding(.top, 6)
                    .padding(.bottom, 12)
                    .transition(.opacity)
            }
        }
    }

    /// One row of the group: a tinted icon, the name, the current value and a chevron that
    /// turns down while the row is expanded.
    private func groupRowLabel(title: String, symbol: String, tint: Color, value: String,
                               valueColor: Color, expanded: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(controller.isBasiliskX ? Color.primary : tint)
                .frame(width: 22, height: 22)
                .background(tint.opacity(controller.isBasiliskX ? 0 : 0.22), in: RoundedRectangle(cornerRadius: 6))
            Text(title).font(.system(size: 12, weight: .medium))
            Spacer(minLength: 6)
            Text(value)
                .font(.system(size: 11.5)).monospacedDigit()
                .foregroundStyle(valueColor)
                .lineLimit(1)
            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.tertiary)
                .rotationEffect(.degrees(expanded ? 90 : 0))
        }
        // The hover wash is an inset rounded shape, like a menu item's or a Control Center
        // row's, rather than an edge-to-edge band: a full-width band ran past the inset
        // separators and read as unfinished. Same 12 × 9 overall padding as before.
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity)
        .contentShape(RoundedRectangle(cornerRadius: 8))
        .hoverHighlight(RoundedRectangle(cornerRadius: 8))
        .padding(.horizontal, 4)
        .padding(.vertical, 2)
    }

    /// Saved remaps do nothing without Accessibility access and the event tap, so the row
    /// says so instead of counting them.
    private var buttonsNeedAccess: Bool {
        !remapper.remappingPermissionsGranted && !remapper.mappings.values.filter { $0 != .passthrough }.isEmpty
    }

    private var buttonsSummary: String {
        if buttonsNeedAccess { return "需要授权" }
        // Resetting a button to "None (default)" stores `.passthrough` rather than removing it.
        let count = remapper.mappings.values.filter { $0 != .passthrough }.count
        return count == 0 ? "" : "已映射 \(count) 个"
    }

    private var profilesSummary: String {
        // A failed apply turns this red (see the row) rather than replacing it, so the row
        // still says which profile is actually active; the error text is in the expanded
        // section.
        if controller.profiles.isEmpty { return "暂无配置" }
        return controller.profiles.first { $0.id == controller.activeProfileID }?.name ?? "未启用"
    }

    // MARK: Footer

    private var appVersion: String { AppInfo.displayVersion }

    private var footer: some View {
        HStack(spacing: 4) {
            Link(destination: ProjectLinks.site) {
                Text(verbatim: "v\(appVersion)")
                    .font(.system(size: 11))
                    // Nothing at rest marks it as a link — the footer should stay quiet — so
                    // hover has to carry the whole affordance: colour and underline together,
                    // since colour alone is easy to miss at 11pt in tertiary grey.
                    .foregroundStyle(versionHovered ? AnyShapeStyle(Color.razerGreenText) : AnyShapeStyle(.tertiary))
                    .underline(versionHovered)
            }
            .buttonStyle(.plain)
            .onHover { versionHovered = $0 }
            .help("打开 MacBasilisk V3X 网站")
            Text(verbatim: "· 非官方").font(.system(size: 11)).foregroundStyle(.tertiary)
            Spacer()
            // One quiet icon, never a banner: the popover is where people spend their time,
            // and anything louder here would read as nagging.
            Link(destination: ProjectLinks.tip) {
                Image(systemName: tipHovered ? "heart.fill" : "heart")
                    .font(.system(size: 12.5))
                    .foregroundStyle(tipHovered ? AnyShapeStyle(Color.razerGreenText) : AnyShapeStyle(.secondary))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { tipHovered = $0 }
            .help("支持上游作者 SorcRR")
            .accessibilityLabel("赞赏原作者 SorcRR")
            .padding(.trailing, 8)
            Button(action: onOpenSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 12.5))
                    // Same hover treatment as the version link beside it — a footer this
                    // quiet needs the cue, and two different ones would be noise.
                    .foregroundStyle(gearHovered ? AnyShapeStyle(Color.razerGreenText) : AnyShapeStyle(.secondary))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { gearHovered = $0 }
            .help("MacBasilisk V3X 设置（⌘,）")
            .accessibilityLabel("设置")
            // The same shortcut as the right-click menu's "Settings…", and every Mac app's.
            .keyboardShortcut(",")
            .padding(.trailing, 6)
            Button("退出") { NSApplication.shared.terminate(nil) }
                .buttonStyle(.borderless)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
    }
}

extension Color {
    /// Convert to an 8-bit RGB triple for the device.
    var rgb: RGB {
        let ns = NSColor(self).usingColorSpace(.sRGB) ?? .red
        return RGB(
            r: UInt8((ns.redComponent * 255).rounded()),
            g: UInt8((ns.greenComponent * 255).rounded()),
            b: UInt8((ns.blueComponent * 255).rounded())
        )
    }
}

extension RGB {
    /// The device triple as a SwiftUI color (inverse of `Color.rgb`).
    var swiftUIColor: Color {
        Color(red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255)
    }
}
