import SwiftUI

struct SettingsItem: Hashable {
    let tab: SettingsTab
    let section: String
    let title: String
    var subtitle: String?
    var keywords = ""

    func matches(_ query: String) -> Bool {
        SettingsSearch.matches(query, in: [section, title, subtitle ?? "", keywords])
    }
}

enum SettingsSearch {
    /// Every word you typed has to start a word in the text, so "space" finds "Spaces" but not "monospaced".
    static func matches(_ query: String, in fields: [String]) -> Bool {
        let wanted = words(query)
        guard !wanted.isEmpty else { return true }
        let available = fields.flatMap(words)
        return wanted.allSatisfy { word in available.contains { $0.hasPrefix(word) } }
    }

    private static func words(_ text: String) -> [String] {
        text.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
    }
}

extension ContainerValues {
    @Entry var settingsItem: SettingsItem?
}

extension EnvironmentValues {
    @Entry var settingsQuery = ""
}

extension SettingsTab {
    func matches(_ query: String) -> Bool {
        titleMatches(query)
            || SettingsSearch.matches(query, in: [keywords])
            || SettingsItem.all.contains { $0.tab == self && $0.matches(query) }
    }

    func titleMatches(_ query: String) -> Bool {
        SettingsSearch.matches(query, in: [title])
    }
}

extension SettingsItem {
    static let permission = SettingsItem(
        tab: .general, section: "Permission", title: "Permission",
        keywords: "accessibility input monitoring access granted grant needed to take your keys while you hold the leader notice a modifier tap")
    static let launchAtLogin = SettingsItem(
        tab: .general, section: "Startup", title: "Launch at login", keywords: "startup")
    static let appVisibility = SettingsItem(
        tab: .general, section: "Startup", title: "Show LeadKey in",
        keywords: "dock menu bar hidden reopen from finder to get back here")
    static let urlActions = SettingsItem(
        tab: .general, section: "Automation", title: "Let leadkey:// URLs run actions",
        subtitle: "Off: URLs can still open the panel and navigate, but never run anything.")

    static let trigger = SettingsItem(
        tab: .leaderKey, section: "Leader key", title: "Trigger",
        keywords: "tap hold modifier then type the keys you can also turn on the launcher")
    static let modifier = SettingsItem(
        tab: .leaderKey, section: "Leader key", title: "Modifier",
        keywords: "your keys go to LeadKey not the app in front using it in a shortcut like ⌘C won't trigger it")
    static let sameApp = SettingsItem(
        tab: .leaderKey, section: "Apps", title: "App key when the app is in front",
        subtitle: "Hide the app, or bring its next window forward.", keywords: "cycle windows same app press again")
    static let instantSpaces = SettingsItem(
        tab: .leaderKey, section: "Apps", title: "Switch Spaces instantly",
        subtitle: "Skip the slide when an app is on another Space. Uses private macOS features, so an update can break it. Needs Accessibility.",
        keywords: "desktop animation")
    static let reactivate = SettingsItem(
        tab: .leaderKey, section: "Panel", title: "Leader key again",
        keywords: "closes leadkey goes back to the top reset hide")
    static let searchEnabled = SettingsItem(
        tab: .launcher, section: "Launcher", title: "Enable launcher",
        subtitle: "Changes when things launch: on, when you let go of the modifier. Off, as soon as you press the key.",
        keywords: "search fuzzy launch apps without giving them a key team microsoft teams your keys always come first")
    static let launcherOnDoubleTap = SettingsItem(
        tab: .launcher, section: "Launcher", title: "Open with a double tap",
        subtitle: "Tap mode: tap the modifier twice and the launcher opens. One tap still opens your keys.",
        keywords: "tap twice")
    static let launcherOnHold = SettingsItem(
        tab: .launcher, section: "Launcher", title: "Open after holding",
        subtitle: "Hold mode: keep holding the modifier and the empty launcher opens, ready for you to type.", keywords: "delay wait")
    static let searchDelay = SettingsItem(
        tab: .launcher, section: "Launcher", title: "Holding time",
        keywords: "delay immediately wait seconds")
    static let launcherOnTyping = SettingsItem(
        tab: .launcher, section: "Launcher", title: "Open after typing",
        subtitle: "Hold mode: type letters that aren't one of your keys and the launcher opens. Off, it stays hidden until you let go.",
        keywords: "letters characters search")
    static let launcherLetters = SettingsItem(
        tab: .launcher, section: "Launcher", title: "Letters needed", keywords: "characters count")
    static let searchHistory = SettingsItem(
        tab: .launcher, section: "Launcher", title: "Remember what you pick",
        subtitle: "If you pick Teams for \"te\", it ranks higher next time. Stays on this Mac.", keywords: "learn rank history frequent")
    static let forgetSearch = SettingsItem(
        tab: .launcher, section: "Launcher", title: "Launcher history",
        subtitle: "Clear what the launcher has learned.", keywords: "forget clear search")

    static let theme = SettingsItem(
        tab: .appearance, section: "Look", title: "Theme",
        subtitle: "What the panel is made of.", keywords: "glass clear frosted solid")
    static let colorScheme = SettingsItem(
        tab: .appearance, section: "Look", title: "Appearance",
        subtitle: "Light or dark, regardless of macOS.", keywords: "light dark system")
    static let accent = SettingsItem(
        tab: .appearance, section: "Look", title: "Accent color",
        subtitle: "Highlights keys, groups and results.", keywords: "colour")
    static let size = SettingsItem(
        tab: .appearance, section: "Text", title: "Size",
        subtitle: "Scales text and panel width.", keywords: "small large")
    static let font = SettingsItem(tab: .appearance, section: "Text", title: "Font", keywords: "typeface rounded monospaced")
    static let opacity = SettingsItem(
        tab: .appearance, section: "Panel", title: "Opacity",
        subtitle: "Make the panel more see-through.", keywords: "transparent transparency")
    static let reduceAnimations = SettingsItem(
        tab: .appearance, section: "Panel", title: "Reduce animations",
        subtitle: "Fade instead of spring. Follows macOS Reduce Motion.", keywords: "motion")
    static let position = SettingsItem(
        tab: .leaderKey, section: "Panel", title: "Pill placement",
        keywords: "position corner top bottom left right")
    static let screen = SettingsItem(
        tab: .appearance, section: "Where", title: "Screen",
        keywords: "display monitor screen with the pointer primary screen")
    static let all: [SettingsItem] = [
        permission, launchAtLogin, appVisibility, urlActions,
        trigger, modifier, sameApp, instantSpaces, reactivate,
        theme, colorScheme, accent, size, font, opacity, reduceAnimations, position, screen,
        searchEnabled, launcherOnDoubleTap, launcherOnHold, searchDelay, launcherOnTyping, launcherLetters, searchHistory, forgetSearch,
    ]
}
