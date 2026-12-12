import Foundation
import Testing
@testable import LeadKey

@MainActor
struct AppVisibilityTests {
    func freshDefaults() -> UserDefaults {
        let name = "AppVisibilityTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func defaultsToMenuBarOnly() {
        #expect(Preferences(defaults: freshDefaults()).appVisibility == .menuBar)
    }

    @Test func migratesHiddenMenuBarIcon() {
        let defaults = freshDefaults()
        defaults.set(false, forKey: "showMenuBarIcon")
        #expect(Preferences(defaults: defaults).appVisibility == .hidden)
    }

    @Test func persists() {
        let defaults = freshDefaults()
        Preferences(defaults: defaults).appVisibility = .dock
        #expect(Preferences(defaults: defaults).appVisibility == .dock)
    }

    @Test func removingMenuBarIconKeepsDockChoice() {
        let preferences = Preferences(defaults: freshDefaults())
        preferences.appVisibility = .menuBarAndDock
        preferences.showsMenuBar = false
        #expect(preferences.appVisibility == .dock)
        preferences.appVisibility = .menuBar
        preferences.showsMenuBar = false
        #expect(preferences.appVisibility == .hidden)
    }

    @Test(arguments: AppVisibility.allCases)
    func roundTripsThroughParts(_ visibility: AppVisibility) {
        #expect(AppVisibility(menuBar: visibility.showsMenuBar, dock: visibility.showsDock) == visibility)
    }
}
