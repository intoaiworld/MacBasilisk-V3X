// SPDX-License-Identifier: GPL-2.0-or-later
// Modified for MacBasilisk V3X by liuru96 on 2026-12-22.
// Part of MacRazer, a control app for Razer mice on macOS. See LICENSE and NOTICE.md.

import SwiftUI

/// The popover's card shape, matched to the app's own `card` so the holiday ones sit in line.
private func holidayCard<Content: View>(tinted: Bool = false, @ViewBuilder _ content: () -> Content) -> some View {
    content()
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tinted ? AnyShapeStyle(HolidayColor.blush) : AnyShapeStyle(Color.primary.opacity(0.10)),
                    in: RoundedRectangle(cornerRadius: 13))
        .overlay {
            if tinted { RoundedRectangle(cornerRadius: 13).strokeBorder(HolidayColor.pink.opacity(0.8), lineWidth: 0.5) }
        }
}

/// The line under the header: the countdown, or the day's greeting.
public struct HolidayHeadline: View {
    @ObservedObject private var holiday = Holiday.shared
    public init() {}

    private static func headline(_ text: String) -> String {
        if text.hasSuffix("until Christmas") { return "距圣诞节还有 \(text.prefix(while: { $0.isNumber })) 天" }
        if text.hasPrefix("The holidays end in") { return "节日还有 \(text.filter(\.isNumber)) 天结束" }
        return ["Christmas Eve. Presents arrive tomorrow": "平安夜快乐，明天就有礼物了",
                "Merry Christmas": "圣诞快乐", "Season's greetings": "节日快乐",
                "Happy New Year": "新年快乐", "Decorations come down after Jan 6": "1 月 6 日后关闭装饰",
                "The holidays end tonight": "节日今晚结束"][text] ?? text
    }

    public var body: some View {
        if holiday.isFestive, let text = holiday.headline {
            HStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 10, weight: .semibold))
                Text(Self.headline(text)).font(.system(size: 11, weight: .medium))
            }
            .foregroundStyle(holiday.phase == .newYearsDay ? HolidayColor.bronze : HolidayColor.red)
            .padding(.horizontal, 4)
            .accessibilityElement(children: .combine)
        }
    }

    private var symbol: String {
        switch holiday.phase {
        case .christmasEve: "moon.stars"
        case .christmasDay, .afterChristmas: "star"
        case .newYearsDay: "sparkles"
        case .windDown, .lastDay: "shippingbox"
        default: "snowflake"
        }
    }
}

/// The first-open banner, and on the last day the notice that the decorations come down.
/// The app shows this only when it has no notice of its own to show: an update, a crash
/// report or a connection problem always comes first.
public struct HolidayNotice: View {
    @ObservedObject private var holiday = Holiday.shared
    /// The person's own theme, named in the banner as what they'd go back to.
    let themeName: String
    public init(themeName: String) { self.themeName = themeName }

    public var body: some View {
        if holiday.bannerPending {
            banner
                .onAppear { holiday.setBannerInView(true) }
                .onDisappear { holiday.setBannerInView(false) }
        } else if holiday.endingNoticePending {
            ending
        }
    }

    private var banner: some View {
        holidayCard(tinted: true) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "gift").font(.system(size: 17)).foregroundStyle(HolidayColor.deepRed)
                VStack(alignment: .leading, spacing: 3) {
                    Text("节日装饰已开启").font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(HolidayColor.wine)
                    Text("装饰会保留到 1 月 6 日。你可以随时在设置中切回“\(themeName)”主题。")
                        .font(.system(size: 11)).foregroundStyle(HolidayColor.deepRed)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        Button("保留装饰") { holiday.keep() }
                            .buttonStyle(HolidayPillButton(filled: true))
                        Button("关闭装饰") { holiday.turnOffFromBanner() }
                            .buttonStyle(HolidayPillButton(filled: false))
                    }
                    .padding(.top, 5)
                }
            }
        }
    }

    private var ending: some View {
        holidayCard(tinted: true) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "shippingbox").font(.system(size: 16)).foregroundStyle(HolidayColor.deepRed)
                VStack(alignment: .leading, spacing: 3) {
                    Text("节日最后一天").font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(HolidayColor.wine)
                    Text("装饰今晚结束，明天恢复“\(themeName)”主题，明年 12 月再见。")
                        .font(.system(size: 11)).foregroundStyle(HolidayColor.deepRed)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Button { holiday.dismissEndingNotice() } label: {
                    Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundStyle(HolidayColor.deepRed)
                        .frame(width: 18, height: 18).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss")
            }
        }
    }
}

struct HolidayPillButton: ButtonStyle {
    let filled: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(filled ? HolidayColor.blush : HolidayColor.wine)
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(filled ? AnyShapeStyle(HolidayColor.deepRed) : AnyShapeStyle(Color.clear), in: Capsule())
            .overlay { if !filled { Capsule().strokeBorder(HolidayColor.pink, lineWidth: 0.5) } }
            .opacity(configuration.isPressed ? 0.75 : 1)
            .contentShape(Capsule())
    }
}

/// The score, the level and how far to the next one, from the first catch. Before it, a hint
/// that the characters can be caught.
public struct HolidayScoreLine: View {
    @ObservedObject private var holiday = Holiday.shared
    @ObservedObject private var game = HolidayGame.shared
    @ObservedObject private var leaderboard = HolidayLeaderboard.shared
    private let onLeaderboard: (() -> Void)?

    /// `onLeaderboard` opens the leaderboard page; the link shows only while there is one.
    public init(onLeaderboard: (() -> Void)? = nil) { self.onLeaderboard = onLeaderboard }

    public var body: some View {
        // Before the first catch, how to play. Then the score, with a one-time ask to join
        // and after that the leaderboard link under it.
        if holiday.isFestive {
            if game.score > 0 {
                VStack(alignment: .leading, spacing: 4) {
                    score
                    if showsLink {
                        // One question at a time: the join card waits for the holiday banner.
                        if leaderboard.showsJoinNudge, !holiday.bannerInLayout { joinNudge } else { link }
                    }
                }
                .padding(.horizontal, 4)
            } else if holiday.isFestive, !holiday.stillMode, !holiday.bannerInLayout {
                // Not while the first-open banner waits for an answer, and not in still mode
                // (Reduce Motion, Low Power): no characters to catch then. A present used
                // before the first catch still shows its countdown. Not `game.canPlay`: the
                // screens going dark would take the hint away and change the popover's height.
                VStack(alignment: .leading, spacing: 6) {
                    hint
                    HolidayPowerUpTimers()
                }
            }
        }
    }

    private var showsLink: Bool { onLeaderboard != nil && leaderboard.isAvailable }

    // MARK: Before the first catch

    private var hint: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                HolidayCastFaces(size: 22)
                Text("抓住圣诞老人").font(.system(size: 12, weight: .semibold)).foregroundStyle(HolidayColor.red)
            }
            Text("圣诞老人和驯鹿会从卡片中探头，精灵和小恶魔藏在设置里。"
                 + "在他们躲起来之前点击他们。")
                .font(.system(size: 11)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if showsLink {
                Button { onLeaderboard?() } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "trophy.fill").font(.system(size: 10)).foregroundStyle(HolidayColor.gold)
                        Text("查看圣诞排行榜").font(.system(size: 11, weight: .semibold))
                        Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    .foregroundStyle(HolidayColor.red)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("查看圣诞排行榜")
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
        .overlay {
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(HolidayColor.gold.opacity(0.55), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        }
    }

    // MARK: After the first catch

    private var joinNudge: some View {
        // The banner's look, so its pill buttons read the same.
        holidayCard(tinted: true) {
            HStack(alignment: .top, spacing: 10) {
                HolidayCharacterArt(character: .santa).frame(width: 26, height: 26).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("抓到了！").font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(HolidayColor.wine)
                    Text("加入圣诞排行榜，看看自己的排名。")
                        .font(.system(size: 11)).foregroundStyle(HolidayColor.deepRed)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        Button("Join") {
                            leaderboard.dismissJoinNudge()
                            onLeaderboard?()
                        }
                        .buttonStyle(HolidayPillButton(filled: true))
                        Button("Not now") { leaderboard.dismissJoinNudge() }
                            .buttonStyle(HolidayPillButton(filled: false))
                    }
                    .padding(.top, 5)
                }
            }
        }
        .padding(.top, 4)
    }

    @ViewBuilder
    private var score: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "hand.raised").font(.system(size: 10.5, weight: .semibold))
                Text("得分 \(game.score)").font(.system(size: 11.5, weight: .semibold))
                Spacer(minLength: 4)
                Text("等级 \(game.level + 1) / \(HolidayGameRules.levelThresholds.count)")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }
            .foregroundStyle(HolidayColor.red)
            ProgressView(value: HolidayGameRules.progress(for: game.score))
                .progressViewStyle(.linear)
                .tint(HolidayColor.deepRed)
                .controlSize(.mini)
            Text(breakdown).font(.system(size: 10.5)).foregroundStyle(.secondary)
            Text(next).font(.system(size: 10.5)).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        // A present used as a power-up, while it runs: its own element, so the score's summary
        // doesn't change every second as it counts down.
        HolidayPowerUpTimers(topPadding: 2)
    }

    private var link: some View {
        Button { onLeaderboard?() } label: {
            HStack(spacing: 5) {
                Image(systemName: "trophy.fill").font(.system(size: 10)).foregroundStyle(HolidayColor.gold)
                Text(leaderboard.joined ? "排行榜" : "加入圣诞排行榜")
                    .font(.system(size: 11, weight: .semibold))
                Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(HolidayColor.red)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, 2)
        .accessibilityLabel(leaderboard.joined ? "Santa leaderboard" : "加入圣诞排行榜")
    }

    /// Every character caught so far, Settings' ones included, so the parts add up to the score.
    private var breakdown: String {
        HolidayCharacter.allCases.compactMap { character in
            guard let n = game.counts[character], n > 0 else { return nil }
            return "\(n) \(character.countName(n))"
        }.joined(separator: " · ")
    }

    /// Past the last level the bar stays full, so this says what's left to play for.
    private var next: String {
        guard let left = HolidayGameRules.pointsToNextLevel(from: game.score) else {
            return leaderboard.rank == 1 ? "All levels completed. Keep catching to hold 1st place."
                : "All levels completed. Keep catching to compete for 1st place."
        }
        return "\(left) more until he gets faster"
    }
}

/// Settings › Appearance: the switch, all season, and the score once there is one.
public struct HolidaySettingsRow: View {
    @ObservedObject private var holiday = Holiday.shared
    @ObservedObject private var game = HolidayGame.shared
    @ObservedObject private var presents = HolidayPresents.shared
    @ObservedObject private var powerUps = HolidayPowerUps.shared
    public init() {}

    public var body: some View {
        if holiday.showsSettingsRow {
            VStack(alignment: .leading, spacing: 6) {
                Toggle(isOn: Binding(get: { holiday.decorationsOn }, set: { holiday.setDecorations(on: $0) })) {
                    HStack(spacing: 8) {
                        HolidayTreeIcon(star: holiday.phase?.hasStar ?? false).frame(width: 16, height: 16)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("节日装饰").font(.system(size: 13))
                            Text("12 月 1 日至 1 月 6 日开启，不影响原有主题。")
                                .font(.system(size: 11)).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .toggleStyle(.switch)
                .tint(HolidayColor.deepRed)
                // Whenever the popover's presents line can show: brings it back after hiding.
                if holiday.presentsStage != nil || (holiday.isFestive && !powerUps.unused.isEmpty && !holiday.stillMode) {
                    Toggle(isOn: Binding(get: { !presents.hidden }, set: { presents.setHidden(!$0) })) {
                        HStack(spacing: 8) {
                            Image(systemName: "gift").font(.system(size: 12)).foregroundStyle(HolidayColor.red)
                                .frame(width: 16, height: 16)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("树下的礼物").font(.system(size: 13))
                                Text("12 月 24 日起在面板显示，直到礼物用完。")
                                    .font(.system(size: 11)).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 8)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .toggleStyle(.switch)
                    .tint(HolidayColor.deepRed)
                    .padding(.top, 4)
                }
                if game.score > 0 {
                    Text("得分 \(game.score) · 等级 \(game.level + 1) / \(HolidayGameRules.levelThresholds.count)")
                        .font(.system(size: 11)).foregroundStyle(HolidayColor.red)
                        .padding(.leading, 24)
                }
                // The clock runs here too while characters can peek in Settings.
                HolidayPowerUpTimers(topPadding: 2).padding(.leading, 24)
            }
        }
    }
}

/// The tree in the popover's header, where the mouse's icon usually is.
public struct HolidayHeaderIcon: View {
    @ObservedObject private var holiday = Holiday.shared
    public init() {}
    public var body: some View {
        HolidayTreeIcon(star: holiday.phase?.hasStar ?? false)
    }
}

/// All four characters' faces in an overlapping row, for the hints that say who to catch.
struct HolidayCastFaces: View {
    var size: CGFloat = 22

    var body: some View {
        HStack(spacing: -size * 0.25) {
            ForEach(HolidayCharacter.allCases, id: \.self) { character in
                HolidayCharacterArt(character: character).frame(width: size, height: size)
            }
        }
        .accessibilityHidden(true)
    }
}
