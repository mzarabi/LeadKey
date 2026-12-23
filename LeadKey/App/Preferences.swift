import Foundation
import Observation

@Observable
final class Preferences {
    @ObservationIgnored private let defaults: UserDefaults

    var triggerMode: TriggerMode { didSet { defaults.set(triggerMode.rawValue, forKey: Keys.triggerMode) } }
    var modifierKey: ModifierKey { didSet { defaults.set(modifierKey.rawValue, forKey: Keys.modifierKey) } }
    var panelScreen: PanelScreen { didSet { defaults.set(panelScreen.rawValue, forKey: Keys.panelScreen) } }
    var reactivateBehavior: ReactivateBehavior { didSet { defaults.set(reactivateBehavior.rawValue, forKey: Keys.reactivate) } }
    var searchEnabled: Bool { didSet { defaults.set(searchEnabled, forKey: Keys.searchEnabled) } }
    /// Open the launcher when the leader has been held for `searchDelay`.
    var launcherOnHold: Bool { didSet { defaults.set(launcherOnHold, forKey: Keys.launcherOnHold) } }
    /// Open the launcher once `launcherMinLetters` letters are typed.
    var launcherOnTyping: Bool { didSet { defaults.set(launcherOnTyping, forKey: Keys.launcherOnTyping) } }
    /// How long to hold the leader, with nothing typed, before the launcher opens.
    var searchDelay: Double { didSet { defaults.set(searchDelay, forKey: Keys.searchDelay) } }
    /// Letters typed (that aren't a key sequence) before the launcher opens without waiting.
    var launcherMinLetters: Int {
        didSet {
            let clamped = Self.launcherLettersRange.clamp(launcherMinLetters)
            if clamped != launcherMinLetters { launcherMinLetters = clamped; return }
            defaults.set(launcherMinLetters, forKey: Keys.launcherMinLetters)
        }
    }
    static let launcherLettersRange = 1...5

    /// How long to hold before the launcher opens, or `nil` for never.
    var launcherHoldDelay: Double? {
        get { launcherOnHold ? searchDelay : nil }
        set {
            launcherOnHold = newValue != nil
            if let newValue { searchDelay = newValue }
        }
    }

    /// How many letters open the launcher, or `nil` for never.
    var launcherTypingLetters: Int? {
        get { launcherOnTyping ? launcherMinLetters : nil }
        set {
            launcherOnTyping = newValue != nil
            if let newValue { launcherMinLetters = newValue }
        }
    }
    var sameAppBehavior: SameAppBehavior { didSet { defaults.set(sameAppBehavior.rawValue, forKey: Keys.sameApp) } }
    var instantSpaceSwitch: Bool { didSet { defaults.set(instantSpaceSwitch, forKey: Keys.instantSpaceSwitch) } }
    var panelPosition: PanelPosition { didSet { defaults.set(panelPosition.rawValue, forKey: Keys.panelPosition) } }
    var appVisibility: AppVisibility { didSet { defaults.set(appVisibility.rawValue, forKey: Keys.appVisibility) } }
    var searchHistoryEnabled: Bool { didSet { defaults.set(searchHistoryEnabled, forKey: Keys.searchHistoryEnabled) } }
    var configPath: String { didSet { defaults.set(configPath, forKey: Keys.configPath) } }
    /// Whether `leadkey://navigate` may run actions. Off by default: any app or web page can open URLs.
    var allowURLActions: Bool { didSet { defaults.set(allowURLActions, forKey: Keys.allowURLActions) } }

    /// The menu bar half of `appVisibility`, for `MenuBarExtra(isInserted:)`. Removing the icon
    /// by ⌘-dragging it out of the menu bar sets this to `false`.
    var showsMenuBar: Bool {
        get { appVisibility.showsMenuBar }
        set { appVisibility = AppVisibility(menuBar: newValue, dock: appVisibility.showsDock) }
    }

    var configURL: URL { URL(filePath: expandTilde(configPath)) }

    private static func option<T: RawRepresentable<String>>(_ defaults: UserDefaults, _ key: String, default value: T) -> T {
        defaults.string(forKey: key).flatMap(T.init(rawValue:)) ?? value
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        triggerMode = Self.option(defaults, Keys.triggerMode, default: .modifierTap)
        modifierKey = Self.option(defaults, Keys.modifierKey, default: .rightCommand)
        panelScreen = Self.option(defaults, Keys.panelScreen, default: .mouse)
        reactivateBehavior = Self.option(defaults, Keys.reactivate, default: .hide)
        searchEnabled = defaults.bool(forKey: Keys.searchEnabled)
        searchDelay = defaults.object(forKey: Keys.searchDelay) as? Double ?? 0.8
        sameAppBehavior = Self.option(defaults, Keys.sameApp, default: .cycleOrHide)
        instantSpaceSwitch = defaults.bool(forKey: Keys.instantSpaceSwitch)
        panelPosition = Self.option(defaults, Keys.panelPosition, default: .bottomRight)
        // Before `appVisibility` there was only a menu bar toggle, and no Dock icon.
        let legacyMenuBar = defaults.object(forKey: Keys.legacyShowMenuBarIcon) as? Bool ?? true
        appVisibility = Self.option(
            defaults, Keys.appVisibility, default: AppVisibility(menuBar: legacyMenuBar, dock: false))
        configPath = defaults.string(forKey: Keys.configPath) ?? Self.defaultConfigPath
        searchHistoryEnabled = defaults.object(forKey: Keys.searchHistoryEnabled) as? Bool ?? true
        launcherOnHold = defaults.object(forKey: Keys.launcherOnHold) as? Bool ?? true
        launcherOnTyping = defaults.object(forKey: Keys.launcherOnTyping) as? Bool ?? true
        launcherMinLetters = Self.launcherLettersRange.clamp(
            defaults.object(forKey: Keys.launcherMinLetters) as? Int ?? 2)
        allowURLActions = defaults.bool(forKey: Keys.allowURLActions)
    }

    /// Setting keys are stored in `UserDefaults`, so renaming one would reset it for existing
    /// users. A few differ from their property names (reactivate, sameApp) for that reason.
    static let defaultConfigPath = "~/.config/leadkey/config.yaml"

    private enum Keys {
        static let triggerMode = "triggerMode"
        static let modifierKey = "modifierKey"
        static let panelScreen = "panelScreen"
        static let reactivate = "reactivateBehavior"
        static let sameApp = "sameAppBehavior"
        static let instantSpaceSwitch = "instantSpaceSwitch"
        static let searchEnabled = "searchEnabled"
        static let searchDelay = "searchDelay"
        static let launcherOnHold = "launcherOnHold"
        static let launcherOnTyping = "launcherOnTyping"
        static let launcherMinLetters = "launcherMinLetters"
        static let panelPosition = "panelPosition"
        static let appVisibility = "appVisibility"
        static let legacyShowMenuBarIcon = "showMenuBarIcon"
        static let configPath = "configPath"
        static let searchHistoryEnabled = "searchHistoryEnabled"
        static let allowURLActions = "allowURLActions"
    }
}

extension ClosedRange {
    func clamp(_ value: Bound) -> Bound { Swift.min(Swift.max(value, lowerBound), upperBound) }
}
