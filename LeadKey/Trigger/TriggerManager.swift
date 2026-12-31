import AppKit
import ApplicationServices
import Observation

nonisolated enum TriggerMode: String, CaseIterable, Identifiable, Sendable {
    case modifierTap
    case modifierHold

    var id: String { rawValue }

    var permissionName: String {
        switch self {
        case .modifierTap: "Input Monitoring"
        case .modifierHold: "Accessibility"
        }
    }
}

/// Tap mode with an active tap: while the panel is up, its keys come through the tap.
protocol TapSessionDelegate: AnyObject {
    var isTapSessionOpen: Bool { get }
    /// - Returns: `true` if the key was used, so it's kept from the app in front.
    func tapSessionHandle(_ press: KeyPress) -> Bool
    /// A click or secure input: the panel is no longer wanted.
    func tapSessionEnded()
}

protocol HoldModeDelegate: AnyObject {
    func holdArmed()
    func holdCanHandle(_ press: KeyPress) -> Bool
    func holdKey(_ press: KeyPress)
    func holdReleased()
    func holdCancelled()
}

@Observable
final class TriggerManager {
    private(set) var mode: TriggerMode = .modifierTap
    private(set) var hasPermission = true
    private(set) var isTapRunning = false

    @ObservationIgnored var onTrigger: () -> Void = {}
    /// A second tap soon after the first, when the launcher is on (it follows `onTrigger`).
    @ObservationIgnored var onDoubleTap: () -> Void = {}
    @ObservationIgnored weak var holdDelegate: HoldModeDelegate?
    @ObservationIgnored weak var tapDelegate: TapSessionDelegate?
    /// Keys swallowed on the way down, so their key-ups and repeats don't reach the app either.
    @ObservationIgnored private var swallowedKeys: Set<UInt16> = []

    /// Whether Tap mode can take keys without the panel needing keyboard focus.
    var swallowsKeysInTapMode: Bool { mode == .modifierTap && isTapRunning && monitor.mode == .active }

    /// Tap mode listens only, unless Accessibility is granted. Then its tap can hold on to the
    /// keys typed after a tap, like Hold mode, and the panel needn't take focus.
    private var wantsActiveTap: Bool { mode == .modifierHold || AXIsProcessTrusted() }

    @ObservationIgnored private let monitor = EventTapMonitor()
    @ObservationIgnored private var tapDetector = ModifierTapDetector(key: .rightCommand)
    @ObservationIgnored private var holdSession = ModifierHoldSession(key: .rightCommand)
    @ObservationIgnored private var permissionPoll: Task<Void, Never>?

    var needsPermission: Bool { !hasPermission }

    init() {
        monitor.onEvent = { [weak self] event in
            self?.handle(event) ?? false
        }
    }

    func configure(mode: TriggerMode, key: ModifierKey, launcherOnDoubleTap: Bool = false) {
        self.mode = mode
        tapDetector = ModifierTapDetector(key: key)
        tapDetector.reportsDoubleTap = launcherOnDoubleTap
        holdSession = ModifierHoldSession(key: key)
        hasPermission = checkPermission()
        if !hasPermission { promptForPermission() }
        restartTap()
    }

    // MARK: Events

    private func handle(_ event: KeyEvent) -> Bool {
        switch mode {
        case .modifierTap:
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

        case .modifierHold:
            let delegate = holdDelegate
            let decision = holdSession.handle(event) { delegate?.holdCanHandle($0) ?? false }
            switch decision.effect {
            case .none:
                break
            case .armed:
                delegate?.holdArmed()
            case .key(let press):
                delegate?.holdKey(press)
            case .released:
                delegate?.holdReleased()
            case .cancel:
                delegate?.holdCancelled()
            }
            return decision.consume
        }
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
        switch mode {
        case .modifierTap: CGPreflightListenEventAccess() || AXIsProcessTrusted()
        case .modifierHold: AXIsProcessTrusted()
        }
    }

    /// Shows the system prompt. macOS only shows it the first time.
    private func promptForPermission() {
        switch mode {
        case .modifierTap:
            CGRequestListenEventAccess()
        case .modifierHold:
            let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
        }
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
        openPrivacySettings(pane: mode == .modifierHold ? "Privacy_Accessibility" : "Privacy_ListenEvent")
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
