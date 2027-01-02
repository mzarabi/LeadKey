import AppKit
import ApplicationServices
import Observation

/// Tap mode with an active tap: while the panel is up, its keys come through the tap.
protocol TapSessionDelegate: AnyObject {
    var isTapSessionOpen: Bool { get }
    /// - Returns: `true` if the key was used, so it's kept from the app in front.
    func tapSessionHandle(_ press: KeyPress) -> Bool
    /// A click or secure input: the panel is no longer wanted.
    func tapSessionEnded()
}

@Observable
final class TriggerManager {
    private(set) var hasPermission = true
    private(set) var isTapRunning = false

    @ObservationIgnored var onTrigger: () -> Void = {}
    /// A second tap soon after the first, when the launcher is on (it follows `onTrigger`).
    @ObservationIgnored var onDoubleTap: () -> Void = {}
    @ObservationIgnored weak var tapDelegate: TapSessionDelegate?
    /// Keys swallowed on the way down, so their key-ups and repeats don't reach the app either.
    @ObservationIgnored private var swallowedKeys: Set<UInt16> = []

    /// Whether Tap mode can take keys without the panel needing keyboard focus.
    var swallowsKeysInTapMode: Bool { isTapRunning && monitor.mode == .active }

    /// The tap listens only, unless Accessibility is granted. Then it can take the keys typed
    /// after a tap, and the panel needn't take focus.
    private var wantsActiveTap: Bool { AXIsProcessTrusted() }

    @ObservationIgnored private let monitor = EventTapMonitor()
    @ObservationIgnored private var tapDetector = ModifierTapDetector(key: .rightCommand)
    @ObservationIgnored private var permissionPoll: Task<Void, Never>?

    var needsPermission: Bool { !hasPermission }

    init() {
        monitor.onEvent = { [weak self] event in
            self?.handle(event) ?? false
        }
    }

    func configure(key: ModifierKey, launcherOnDoubleTap: Bool = false) {
        tapDetector = ModifierTapDetector(key: key)
        tapDetector.reportsDoubleTap = launcherOnDoubleTap
        hasPermission = checkPermission()
        if !hasPermission { promptForPermission() }
        restartTap()
    }

    // MARK: Events

    private func handle(_ event: KeyEvent) -> Bool {
        let detectorEvent: ModifierTapDetector.Event? = switch event {
        case let .flagsChanged(keyCode, flags, time): .flagsChanged(keyCode: keyCode, flags: flags, time: time)
        case let .keyDown(_, _, _, time): .keyDown(time: time)
        case let .mouseDown(time): .mouseDown(time: time)
        case .keyUp: nil
        }
        switch detectorEvent.map({ tapDetector.detect($0) }) ?? .none {
        case .none: break
        case .tap: onTrigger()
        case .doubleTap: onDoubleTap()
        }
        return handleTapSession(event)
    }

    /// Keys typed while the tap-opened panel is up go to it instead of the app in front.
    private func handleTapSession(_ event: KeyEvent) -> Bool {
        guard monitor.mode == .active else { return false }
        switch event {
        case let .keyUp(keyCode):
            return swallowedKeys.remove(keyCode) != nil
        case let .keyDown(press, isRepeat, secureInput, _):
            if isRepeat, swallowedKeys.contains(press.keyCode) { return true }
            guard let delegate = tapDelegate, delegate.isTapSessionOpen else { return false }
            guard !secureInput else {
                delegate.tapSessionEnded()
                return false
            }
            guard delegate.tapSessionHandle(press) else { return false }
            swallowedKeys.insert(press.keyCode)
            return true
        case .mouseDown:
            if let delegate = tapDelegate, delegate.isTapSessionOpen { delegate.tapSessionEnded() }
            return false
        case .flagsChanged:
            return false
        }
    }

    // MARK: Permissions

    private func checkPermission() -> Bool {
        CGPreflightListenEventAccess() || AXIsProcessTrusted()
    }

    /// Shows the system prompt. macOS only shows it the first time.
    private func promptForPermission() {
        CGRequestListenEventAccess()
    }

    func requestAccess() {
        promptForPermission()
        openPrivacySettings()
        refreshAccess()
    }

    /// For features that need Accessibility whichever way LeadKey is triggered.
    func requestAccessibility() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        openPrivacySettings(pane: "Privacy_Accessibility")
    }

    func openPrivacySettings() {
        openPrivacySettings(pane: "Privacy_ListenEvent")
    }

    private func openPrivacySettings(pane: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") {
            NSWorkspace.shared.open(url)
        }
    }

    func refreshAccess() {
        let granted = checkPermission()
        let modeChanged = isTapRunning && monitor.mode != (wantsActiveTap ? .active : .listenOnly)
        guard granted != hasPermission || !isTapRunning || modeChanged else { return }
        hasPermission = granted
        restartTap()
    }

    // MARK: Tap lifecycle

    private func restartTap() {
        monitor.stop()
        // A listen-only tap can be created without permission but then gets no key events, so
        // only count it as running once permission is there.
        isTapRunning = hasPermission && monitor.start(mode: wantsActiveTap ? .active : .listenOnly)
        if isTapRunning {
            permissionPoll?.cancel()
            permissionPoll = nil
        } else if permissionPoll == nil {
            permissionPoll = Task { [weak self] in
                // Back off from 2 s to 10 s so a user who never grants access isn't polled constantly.
                var delay = 2
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(delay))
                    delay = min(delay * 2, 10)
                    guard let self else { return }
                    if self.checkPermission() {
                        self.permissionPoll = nil
                        self.hasPermission = true
                        self.restartTap()
                        return
                    }
                }
            }
        }
    }
}
