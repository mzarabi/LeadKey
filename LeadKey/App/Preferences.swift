import Foundation
import Observation

@Observable
final class Preferences {
    @ObservationIgnored private let defaults: UserDefaults

    var triggerMode: TriggerMode { didSet { defaults.set(triggerMode.rawValue, forKey: Keys.triggerMode) } }
    var modifierKey: ModifierKey { didSet { defaults.set(modifierKey.rawValue, forKey: Keys.modifierKey) } }
    var doubleTap: Bool { didSet { defaults.set(doubleTap, forKey: Keys.doubleTap) } }
    var panelScreen: PanelScreen { didSet { defaults.set(panelScreen.rawValue, forKey: Keys.panelScreen) } }
    var cheatsheetAfterPause: Bool { didSet { defaults.set(cheatsheetAfterPause, forKey: Keys.cheatsheetAfterPause) } }
    var cheatsheetDelay: Double { didSet { defaults.set(cheatsheetDelay, forKey: Keys.cheatsheetDelay) } }
    var reactivateBehavior: ReactivateBehavior { didSet { defaults.set(reactivateBehavior.rawValue, forKey: Keys.reactivate) } }
    var searchEnabled: Bool { didSet { defaults.set(searchEnabled, forKey: Keys.searchEnabled) } }
    var searchDelay: Double { didSet { defaults.set(searchDelay, forKey: Keys.searchDelay) } }
    var sameAppBehavior: SameAppBehavior { didSet { defaults.set(sameAppBehavior.rawValue, forKey: Keys.sameApp) } }
    var instantSpaceSwitch: Bool { didSet { defaults.set(instantSpaceSwitch, forKey: Keys.instantSpaceSwitch) } }
    var panelPosition: PanelPosition { didSet { defaults.set(panelPosition.rawValue, forKey: Keys.panelPosition) } }
    var appVisibility: AppVisibility { didSet { defaults.set(appVisibility.rawValue, forKey: Keys.appVisibility) } }
    var panelOpacity: Double {
        didSet {
            let clamped = Self.opacityRange.clamp(panelOpacity)
            if clamped != panelOpacity { panelOpacity = clamped; return }
            defaults.set(panelOpacity, forKey: Keys.panelOpacity)
        }
    }
    static let opacityRange = 0.5...1.0
    var reduceAnimations: Bool { didSet { defaults.set(reduceAnimations, forKey: Keys.reduceAnimations) } }
    var tabBehavior: TabBehavior { didSet { defaults.set(tabBehavior.rawValue, forKey: Keys.tabBehavior) } }
    var panelTheme: PanelTheme { didSet { defaults.set(panelTheme.rawValue, forKey: Keys.panelTheme) } }
    var panelSize: PanelSize { didSet { defaults.set(panelSize.rawValue, forKey: Keys.panelSize) } }
    var panelFont: PanelFont { didSet { defaults.set(panelFont.rawValue, forKey: Keys.panelFont) } }
    var panelAccent: PanelAccent { didSet { defaults.set(panelAccent.rawValue, forKey: Keys.panelAccent) } }
    var colorScheme: ColorSchemeOverride { didSet { defaults.set(colorScheme.rawValue, forKey: Keys.colorScheme) } }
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
        doubleTap = defaults.bool(forKey: Keys.doubleTap)
        panelScreen = Self.option(defaults, Keys.panelScreen, default: .mouse)
        cheatsheetAfterPause = defaults.object(forKey: Keys.cheatsheetAfterPause) as? Bool ?? true
        cheatsheetDelay = defaults.object(forKey: Keys.cheatsheetDelay) as? Double ?? 0.8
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
        panelOpacity = Self.opacityRange.clamp(defaults.object(forKey: Keys.panelOpacity) as? Double ?? 1)
        reduceAnimations = defaults.bool(forKey: Keys.reduceAnimations)
        tabBehavior = Self.option(defaults, Keys.tabBehavior, default: .lastApp)
        panelTheme = Self.option(defaults, Keys.panelTheme, default: .glass)
        panelSize = Self.option(defaults, Keys.panelSize, default: .medium)
        panelFont = Self.option(defaults, Keys.panelFont, default: .system)
        panelAccent = Self.option(defaults, Keys.panelAccent, default: .system)
        colorScheme = Self.option(defaults, Keys.colorScheme, default: .system)
        searchHistoryEnabled = defaults.object(forKey: Keys.searchHistoryEnabled) as? Bool ?? true
        allowURLActions = defaults.bool(forKey: Keys.allowURLActions)
    }

    /// Setting keys are stored in `UserDefaults`, so renaming one would reset it for existing
    /// users. A few differ from their property names (reactivate, sameApp, colorScheme) for that reason.
    static let defaultConfigPath = "~/.config/leadkey/config.yaml"

    private enum Keys {
        static let triggerMode = "triggerMode"
        static let modifierKey = "modifierKey"
        static let doubleTap = "doubleTap"
        static let panelScreen = "panelScreen"
        static let cheatsheetAfterPause = "cheatsheetAfterPause"
        static let cheatsheetDelay = "cheatsheetDelay"
        static let reactivate = "reactivateBehavior"
        static let sameApp = "sameAppBehavior"
        static let instantSpaceSwitch = "instantSpaceSwitch"
        static let searchEnabled = "searchEnabled"
        static let searchDelay = "searchDelay"
        static let panelPosition = "panelPosition"
        static let appVisibility = "appVisibility"
        static let legacyShowMenuBarIcon = "showMenuBarIcon"
        static let configPath = "configPath"
        static let panelOpacity = "panelOpacity"
        static let reduceAnimations = "reduceAnimations"
        static let tabBehavior = "tabBehavior"
        static let panelTheme = "panelTheme"
        static let panelSize = "panelSize"
        static let panelFont = "panelFont"
        static let panelAccent = "panelAccent"
        static let colorScheme = "colorSchemeOverride"
        static let searchHistoryEnabled = "searchHistoryEnabled"
        static let allowURLActions = "allowURLActions"
    }
}

extension ClosedRange where Bound == Double {
    func clamp(_ value: Double) -> Double { Swift.min(Swift.max(value, lowerBound), upperBound) }
}
