import AppKit
import ApplicationServices

nonisolated enum AppToggleStep: Equatable, Sendable {
    case open
    case hide
    case cycle
}

/// The rcmd-style "press the same key again" behavior for app keys: hide the app or cycle its
/// windows when it's already in front.
enum AppToggle {
    /// - Parameters:
    ///   - isFrontmost: the app is running and in front.
    ///   - windowCount: its standard, non-minimized windows.
    ///   - canCycle: LeadKey has Accessibility, which raising a window needs.
    nonisolated static func step(
        isFrontmost: Bool,
        windowCount: Int,
        canCycle: Bool,
        behavior: SameAppBehavior
    ) -> AppToggleStep {
        guard isFrontmost else { return .open }
        let cycles = canCycle && windowCount >= 2
        switch behavior {
        case .hide: return .hide
        case .cycleWindows: return cycles ? .cycle : .open
        case .cycleOrHide: return cycles ? .cycle : .hide
        }
    }

    /// Hides, cycles or opens the app at `url`. Returns `false` when the caller should open it
    /// the usual way.
    static func perform(appAt url: URL, behavior: SameAppBehavior, instantSpaces: Bool = false) -> Bool {
        guard
            let bundleID = Bundle(url: url)?.bundleIdentifier,
            let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first
        else { return false }

        let isFrontmost = NSWorkspace.shared.frontmostApplication?.bundleIdentifier == bundleID
        let canCycle = AXIsProcessTrusted()
        let windows = isFrontmost && canCycle ? windows(of: app) : []

        switch step(isFrontmost: isFrontmost, windowCount: windows.count, canCycle: canCycle, behavior: behavior) {
        case .open:
            return (instantSpaces && jumpToOtherSpace(app, isFrontmost: isFrontmost))
                || raiseWindowOnOtherSpace(of: app, isFrontmost: isFrontmost)
        case .hide:
            app.hide()
        case .cycle:
            return cycleWindows(of: app, forward: true)
        }
        return true
    }

    private static func jumpToOtherSpace(_ app: NSRunningApplication, isFrontmost: Bool) -> Bool {
        guard !isFrontmost, !app.isHidden else { return false }
        return InstantSpace.jump(toWindowOf: app.processIdentifier, activate: {
            app.activate(from: NSRunningApplication.current, options: [.activateAllWindows])
        }, completion: {
            if !app.isActive { app.activate(from: NSRunningApplication.current, options: []) }
        })
    }

    private static func raiseWindowOnOtherSpace(of app: NSRunningApplication, isFrontmost: Bool) -> Bool {
        guard !isFrontmost, !app.isHidden, AXIsProcessTrusted() else { return false }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        let onThisSpace = !windows(of: app).isEmpty
        guard !onThisSpace,
              let window = attribute(element, kAXMainWindowAttribute) ?? attribute(element, kAXFocusedWindowAttribute),
              CFGetTypeID(window) == AXUIElementGetTypeID() else { return false }
        let target = unsafeBitCast(window, to: AXUIElement.self)
        guard AXUIElementPerformAction(target, kAXRaiseAction as CFString) == .success else { return false }
        app.activate(from: NSRunningApplication.current, options: [])
        return true
    }

    /// Brings the next window of `app` forward, or the previous one. Needs Accessibility and at
    /// least two windows; returns `false` otherwise.
    @discardableResult
    static func cycleWindows(of app: NSRunningApplication, forward: Bool) -> Bool {
        guard AXIsProcessTrusted() else { return false }
        let windows = windows(of: app)
        guard windows.count >= 2 else { return false }
        // The list is front to back, so raising the backmost each time visits every window;
        // going back raises the one behind the front window instead.
        let window = forward ? windows[windows.count - 1] : windows[1]
        AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue)
        AXUIElementPerformAction(window, kAXRaiseAction as CFString)
        app.activate()
        return true
    }

    private static func windows(of app: NSRunningApplication) -> [AXUIElement] {
        let element = AXUIElementCreateApplication(app.processIdentifier)
        var value: CFTypeRef?
        guard
            AXUIElementCopyAttributeValue(element, kAXWindowsAttribute as CFString, &value) == .success,
            let windows = value as? [AXUIElement]
        else { return [] }

        return windows.filter { window in
            attribute(window, kAXSubroleAttribute) as? String == kAXStandardWindowSubrole as String
                && attribute(window, kAXMinimizedAttribute) as? Bool != true
        }
    }

    private static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }
}
