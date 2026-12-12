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

nonisolated enum ReactivateBehavior: String, CaseIterable, Identifiable, Sendable {
    case hide, reset
    var id: String { rawValue }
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
    var panelPosition: PanelPosition { didSet { defaults.set(panelPosition.rawValue, forKey: Keys.panelPosition) } }
    var forceUSLayout: Bool { didSet { defaults.set(forceUSLayout, forKey: Keys.forceUSLayout) } }
    var showMenuBarIcon: Bool { didSet { defaults.set(showMenuBarIcon, forKey: Keys.showMenuBarIcon) } }
    var configPath: String { didSet { defaults.set(configPath, forKey: Keys.configPath) } }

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
        panelPosition = defaults.string(forKey: Keys.panelPosition).flatMap(PanelPosition.init) ?? .bottomRight
        forceUSLayout = defaults.bool(forKey: Keys.forceUSLayout)
        showMenuBarIcon = defaults.object(forKey: Keys.showMenuBarIcon) as? Bool ?? true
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
        static let panelPosition = "panelPosition"
        static let forceUSLayout = "forceUSLayout"
        static let showMenuBarIcon = "showMenuBarIcon"
        static let configPath = "configPath"
    }
}
