import Foundation
import Observation

@Observable
final class Preferences {
    @ObservationIgnored private let defaults: UserDefaults

    var modifierKey: ModifierKey { didSet { defaults.set(modifierKey.rawValue, forKey: Keys.modifierKey) } }
    var panelScreen: PanelScreen { didSet { defaults.set(panelScreen.rawValue, forKey: Keys.panelScreen) } }
    var reactivateBehavior: ReactivateBehavior { didSet { defaults.set(reactivateBehavior.rawValue, forKey: Keys.reactivate) } }
    var searchMatching: SearchMatching { didSet { defaults.set(searchMatching.rawValue, forKey: Keys.searchMatching) } }
    var searchEnabled: Bool { didSet { defaults.set(searchEnabled, forKey: Keys.searchEnabled) } }
    var sameAppBehavior: SameAppBehavior { didSet { defaults.set(sameAppBehavior.rawValue, forKey: Keys.sameApp) } }
    var instantSpaceSwitch: Bool { didSet { defaults.set(instantSpaceSwitch, forKey: Keys.instantSpaceSwitch) } }
    var panelPosition: PanelPosition { didSet { defaults.set(panelPosition.rawValue, forKey: Keys.panelPosition) } }
    var appVisibility: AppVisibility { didSet { defaults.set(appVisibility.rawValue, forKey: Keys.appVisibility) } }
    var searchHistoryEnabled: Bool { didSet { defaults.set(searchHistoryEnabled, forKey: Keys.searchHistoryEnabled) } }
    var configPath: String { didSet { defaults.set(configPath, forKey: Keys.configPath) } }
    /// Whether `leadkey://navigate` may run actions. Off by default: any app or web page can open URLs.
    var allowURLActions: Bool { didSet { defaults.set(allowURLActions, forKey: Keys.allowURLActions) } }

    /// The menu bar half of `appVisibility`, for `MenuBarExtra(isInserted:)`.
    var showsMenuBar: Bool { appVisibility.showsMenuBar }

    var configURL: URL { URL(filePath: expandTilde(configPath)) }

    private static func option<T: RawRepresentable<String>>(_ defaults: UserDefaults, _ key: String, default value: T) -> T {
        defaults.string(forKey: key).flatMap(T.init(rawValue:)) ?? value
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        modifierKey = Self.option(defaults, Keys.modifierKey, default: .rightCommand)
        panelScreen = Self.option(defaults, Keys.panelScreen, default: .mouse)
        reactivateBehavior = Self.option(defaults, Keys.reactivate, default: .hide)
        searchEnabled = defaults.bool(forKey: Keys.searchEnabled)
        searchMatching = Self.option(defaults, Keys.searchMatching, default: .balanced)
        sameAppBehavior = Self.option(defaults, Keys.sameApp, default: .cycleOrHide)
        instantSpaceSwitch = defaults.bool(forKey: Keys.instantSpaceSwitch)
        panelPosition = Self.option(defaults, Keys.panelPosition, default: .bottomRight)
        // Before `appVisibility` there was only a menu bar toggle, and no Dock icon.
        let legacyMenuBar = defaults.object(forKey: Keys.legacyShowMenuBarIcon) as? Bool ?? true
        appVisibility = Self.option(
            defaults, Keys.appVisibility, default: AppVisibility(menuBar: legacyMenuBar, dock: false))
        configPath = defaults.string(forKey: Keys.configPath) ?? Self.defaultConfigPath
        searchHistoryEnabled = defaults.object(forKey: Keys.searchHistoryEnabled) as? Bool ?? true
        allowURLActions = defaults.bool(forKey: Keys.allowURLActions)
        // Hold mode and its search options were removed.
        Keys.removed.forEach(defaults.removeObject(forKey:))
    }

    /// Setting keys are stored in `UserDefaults`, so renaming one would reset it for existing
    /// users. A few differ from their property names (reactivate, sameApp) for that reason.
    static let defaultConfigPath = "~/.config/leadkey/config.yaml"

    private enum Keys {
        static let modifierKey = "modifierKey"
        static let panelScreen = "panelScreen"
        static let reactivate = "reactivateBehavior"
        static let sameApp = "sameAppBehavior"
        static let instantSpaceSwitch = "instantSpaceSwitch"
        static let searchEnabled = "searchEnabled"
        static let searchMatching = "searchMatching"
        static let panelPosition = "panelPosition"
        static let appVisibility = "appVisibility"
        static let legacyShowMenuBarIcon = "showMenuBarIcon"
        static let configPath = "configPath"
        static let searchHistoryEnabled = "searchHistoryEnabled"
        static let allowURLActions = "allowURLActions"
        static let removed = ["triggerMode", "searchDelay", "launcherOnHold", "launcherOnTyping", "launcherMinLetters"]
    }
}

extension ClosedRange {
    func clamp(_ value: Bound) -> Bound { Swift.min(Swift.max(value, lowerBound), upperBound) }
}
