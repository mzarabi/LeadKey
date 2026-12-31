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
        tab: .general, section: "Apps", title: "App key when the app is in front",
        subtitle: "Hide the app, or bring its next window forward.", keywords: "cycle windows same app press again")
    static let instantSpaces = SettingsItem(
        tab: .general, section: "Apps", title: "Switch Spaces instantly",
        subtitle: "Skip the slide when an app is on another Space. Uses private macOS features, so an update can break it. Needs Accessibility.",
        keywords: "desktop animation")
    static let reactivate = SettingsItem(
        tab: .general, section: "Panel", title: "Leader key again",
        keywords: "closes leadkey goes back to the top reset hide")
    static let searchEnabled = SettingsItem(
        tab: .launcher, section: "Launcher", title: "Enable launcher",
        keywords: "hold mode keys run when you let go search fuzzy launch apps without giving them a key team microsoft teams double tap")
    static let launcherOnHold = SettingsItem(
        tab: .launcher, section: "Hold mode", title: "Open after holding",
        subtitle: "Keep holding the modifier and an empty launcher opens.", keywords: "delay wait seconds immediately never")
    static let launcherOnTyping = SettingsItem(
        tab: .launcher, section: "Hold mode", title: "Open after typing",
        subtitle: "Letters that aren't one of your keys. Never keeps it hidden until you let go.",
        keywords: "letters characters search never")
    static let searchHistory = SettingsItem(
        tab: .launcher, section: "History", title: "Remember what you pick",
        subtitle: "If you pick Teams for \"te\", it ranks higher next time. Stays on this Mac.",
        keywords: "learn rank history")
    static let forgetHistory = SettingsItem(
        tab: .launcher, section: "History", title: "Forget what you've picked",
        keywords: "history clear delete reset")

    static let position = SettingsItem(
        tab: .general, section: "Panel", title: "Pill placement",
        keywords: "position corner top bottom left right")
    static let screen = SettingsItem(
        tab: .general, section: "Panel", title: "Screen",
        keywords: "display monitor screen with the pointer primary screen")
    static let all: [SettingsItem] = [
        permission, launchAtLogin, appVisibility, sameApp, instantSpaces,
        position, screen, reactivate, urlActions,
        trigger, modifier,
        searchEnabled, launcherOnHold, launcherOnTyping, searchHistory, forgetHistory,
    ]
}
