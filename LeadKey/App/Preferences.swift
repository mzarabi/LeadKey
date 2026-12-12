import Foundation
import Observation

nonisolated enum PanelScreen: String, CaseIterable, Identifiable, Sendable {
    case mouse, primary
    var id: String { rawValue }
}

/// Where the pill and cheatsheet sit on screen.
nonisolated enum PanelPosition: String, CaseIterable, Identifiable, Sendable {
    case topLeft, topCenter, topRight, bottomLeft, bottomCenter, bottomRight
    var id: String { rawValue }

    var title: String {
        switch self {
        case .topLeft: "Top left"
        case .topCenter: "Top center"
        case .topRight: "Top right"
        case .bottomLeft: "Bottom left"
        case .bottomCenter: "Bottom center"
        case .bottomRight: "Bottom right"
        }
    }

    var isTop: Bool { self == .topLeft || self == .topCenter || self == .topRight }
    var isLeft: Bool { self == .topLeft || self == .bottomLeft }
    var isRight: Bool { self == .topRight || self == .bottomRight }
}

/// Where LeadKey shows itself besides the panel: the menu bar, the Dock, both or neither.
nonisolated enum AppVisibility: String, CaseIterable, Identifiable, Sendable {
    case menuBar, menuBarAndDock, dock, hidden
    var id: String { rawValue }

    var title: String {
        switch self {
        case .menuBar: "Menu bar only"
        case .menuBarAndDock: "Menu bar and Dock"
        case .dock: "Dock only"
        case .hidden: "Neither"
        }
    }

    var showsMenuBar: Bool { self == .menuBar || self == .menuBarAndDock }
    var showsDock: Bool { self == .dock || self == .menuBarAndDock }

    init(menuBar: Bool, dock: Bool) {
        self = switch (menuBar, dock) {
        case (true, true): .menuBarAndDock
        case (true, false): .menuBar
        case (false, true): .dock
        case (false, false): .hidden
        }
    }
}

nonisolated enum ReactivateBehavior: String, CaseIterable, Identifiable, Sendable {
    case hide, reset
    var id: String { rawValue }
}

/// What an app key does when that app is already in front.
nonisolated enum SameAppBehavior: String, CaseIterable, Identifiable, Sendable {
    case hide, cycleWindows, cycleOrHide
    var id: String { rawValue }

    var title: String {
        switch self {
        case .hide: "Hide the app"
        case .cycleWindows: "Cycle its windows"
        case .cycleOrHide: "Cycle windows, hide if only one"
        }
    }
}

/// User settings, persisted to `UserDefaults`.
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
    /// Hold-mode search: how long after the last key the results appear.
    var searchDelay: Double { didSet { defaults.set(searchDelay, forKey: Keys.searchDelay) } }
    var sameAppBehavior: SameAppBehavior { didSet { defaults.set(sameAppBehavior.rawValue, forKey: Keys.sameApp) } }
    var panelPosition: PanelPosition { didSet { defaults.set(panelPosition.rawValue, forKey: Keys.panelPosition) } }
    var appVisibility: AppVisibility { didSet { defaults.set(appVisibility.rawValue, forKey: Keys.appVisibility) } }
    var configPath: String { didSet { defaults.set(configPath, forKey: Keys.configPath) } }

    /// The menu bar half of `appVisibility`, for `MenuBarExtra(isInserted:)`. Removing the icon
    /// by ⌘-dragging it out of the menu bar sets this to `false`.
    var showsMenuBar: Bool {
        get { appVisibility.showsMenuBar }
        set { appVisibility = AppVisibility(menuBar: newValue, dock: appVisibility.showsDock) }
    }

    var configURL: URL { URL(filePath: (configPath as NSString).expandingTildeInPath) }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        triggerMode = defaults.string(forKey: Keys.triggerMode).flatMap(TriggerMode.init) ?? .modifierTap
        modifierKey = defaults.string(forKey: Keys.modifierKey).flatMap(ModifierKey.init) ?? .rightCommand
        doubleTap = defaults.bool(forKey: Keys.doubleTap)
        panelScreen = defaults.string(forKey: Keys.panelScreen).flatMap(PanelScreen.init) ?? .mouse
        cheatsheetAfterPause = defaults.object(forKey: Keys.cheatsheetAfterPause) as? Bool ?? true
        cheatsheetDelay = defaults.object(forKey: Keys.cheatsheetDelay) as? Double ?? 0.8
        reactivateBehavior = defaults.string(forKey: Keys.reactivate).flatMap(ReactivateBehavior.init) ?? .hide
        searchDelay = defaults.object(forKey: Keys.searchDelay) as? Double ?? 0.8
        sameAppBehavior = defaults.string(forKey: Keys.sameApp).flatMap(SameAppBehavior.init) ?? .cycleOrHide
        panelPosition = defaults.string(forKey: Keys.panelPosition).flatMap(PanelPosition.init) ?? .bottomRight
        // Before `appVisibility` there was only a menu bar toggle, and no Dock icon.
        let legacyMenuBar = defaults.object(forKey: Keys.legacyShowMenuBarIcon) as? Bool ?? true
        appVisibility = defaults.string(forKey: Keys.appVisibility).flatMap(AppVisibility.init)
            ?? AppVisibility(menuBar: legacyMenuBar, dock: false)
        configPath = defaults.string(forKey: Keys.configPath) ?? Self.defaultConfigPath
    }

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
        static let searchDelay = "searchDelay"
        static let panelPosition = "panelPosition"
        static let appVisibility = "appVisibility"
        static let legacyShowMenuBarIcon = "showMenuBarIcon"
        static let configPath = "configPath"
    }
}
