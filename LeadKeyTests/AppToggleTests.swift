import Foundation
import Testing
@testable import LeadKey

struct AppToggleTests {
    @Test(arguments: SameAppBehavior.allCases)
    func opensWhenNotInFront(behavior: SameAppBehavior) {
        #expect(AppToggle.step(isFrontmost: false, windowCount: 3, canCycle: true, behavior: behavior) == .open)
    }

    @Test(arguments: [0, 1, 2, 5], [true, false])
    func hideAlwaysHides(windows: Int, canCycle: Bool) {
        #expect(AppToggle.step(isFrontmost: true, windowCount: windows, canCycle: canCycle, behavior: .hide) == .hide)
    }

    @Test func cycleWindowsCyclesWithSeveralWindows() {
        #expect(AppToggle.step(isFrontmost: true, windowCount: 2, canCycle: true, behavior: .cycleWindows) == .cycle)
    }

    @Test(arguments: [0, 1])
    func cycleWindowsLeavesASingleWindowAlone(windows: Int) {
        #expect(AppToggle.step(isFrontmost: true, windowCount: windows, canCycle: true, behavior: .cycleWindows) == .open)
    }

    @Test func cycleWindowsWithoutAccessibilityDoesNothing() {
        #expect(AppToggle.step(isFrontmost: true, windowCount: 3, canCycle: false, behavior: .cycleWindows) == .open)
    }

    @Test func cycleOrHideCyclesWithSeveralWindows() {
        #expect(AppToggle.step(isFrontmost: true, windowCount: 2, canCycle: true, behavior: .cycleOrHide) == .cycle)
    }

    @Test(arguments: [0, 1])
    func cycleOrHideHidesASingleWindow(windows: Int) {
        #expect(AppToggle.step(isFrontmost: true, windowCount: windows, canCycle: true, behavior: .cycleOrHide) == .hide)
    }

    @Test func cycleOrHideWithoutAccessibilityHides() {
        #expect(AppToggle.step(isFrontmost: true, windowCount: 3, canCycle: false, behavior: .cycleOrHide) == .hide)
    }

    @MainActor
    @Test func preferenceDefaultsAndPersists() {
        let name = "AppToggleTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }

        #expect(Preferences(defaults: defaults).sameAppBehavior == .cycleOrHide)
        Preferences(defaults: defaults).sameAppBehavior = .hide
        #expect(Preferences(defaults: defaults).sameAppBehavior == .hide)
    }
}
