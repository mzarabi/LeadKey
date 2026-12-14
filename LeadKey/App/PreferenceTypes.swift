import Foundation

/// A setting with a fixed set of choices, stored by raw value. `title` defaults to the
/// capitalized raw value; enums with friendlier wording override it.
nonisolated protocol PreferenceOption: RawRepresentable, CaseIterable, Identifiable, Sendable where RawValue == String {
    var title: String { get }
}

nonisolated extension PreferenceOption {
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

nonisolated enum PanelScreen: String, PreferenceOption {
    case mouse, primary
}

/// Where the pill and cheatsheet sit on screen.
nonisolated enum PanelPosition: String, PreferenceOption {
    case topLeft, topCenter, topRight, bottomLeft, bottomCenter, bottomRight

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
nonisolated enum AppVisibility: String, PreferenceOption {
    case menuBar, menuBarAndDock, dock, hidden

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

nonisolated enum ReactivateBehavior: String, PreferenceOption {
    case hide, reset
}

/// What an app key does when that app is already in front.
nonisolated enum SameAppBehavior: String, PreferenceOption {
    case hide, cycleWindows, cycleOrHide

    var title: String {
        switch self {
        case .hide: "Hide the app"
        case .cycleWindows: "Cycle its windows"
        case .cycleOrHide: "Cycle windows, hide if only one"
        }
    }
}

/// What the panel is made of.
nonisolated enum PanelTheme: String, PreferenceOption {
    case glass, frosted, solid

    var title: String {
        switch self {
        case .glass: "Glass"
        case .frosted: "Frosted"
        case .solid: "Solid"
        }
    }
}

nonisolated enum PanelSize: String, PreferenceOption {
    case small, medium, large

    /// Multiplier for text and the widths of the cheatsheet and search.
    var scale: Double {
        switch self {
        case .small: 0.9
        case .medium: 1
        case .large: 1.2
        }
    }
}

nonisolated enum PanelFont: String, PreferenceOption {
    case system, rounded, serif, monospaced
}

nonisolated enum PanelAccent: String, PreferenceOption {
    case system, blue, purple, pink, red, orange, yellow, green, graphite
}

nonisolated enum ColorSchemeOverride: String, PreferenceOption {
    case system, light, dark
}

/// What Tab does while the leader key is held and no search is open.
nonisolated enum TabBehavior: String, PreferenceOption {
    case lastApp, cycleWindows, off

    var title: String {
        switch self {
        case .lastApp: "Switch to the last app"
        case .cycleWindows: "Cycle the app's windows"
        case .off: "Nothing"
        }
    }
}
