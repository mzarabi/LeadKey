import AppKit
import ApplicationServices
import KeyboardShortcuts
import Observation

extension KeyboardShortcuts.Name {
    static let activate = Self("activate")
}

nonisolated enum TriggerMode: String, CaseIterable, Identifiable, Sendable {
    /// Tap a modifier on its own, then type in the panel. Needs Input Monitoring.
    case modifierTap
    /// Hold a modifier and type the sequence while holding it. Needs Accessibility.
    case modifierHold
    /// A regular key combination. Needs nothing.
    case shortcut

    var id: String { rawValue }

    var permissionName: String? {
        switch self {
        case .modifierTap: "Input Monitoring"
        case .modifierHold: "Accessibility"
        case .shortcut: nil
        }
    }
}

/// Receives hold-mode events. Implemented by the panel controller.
protocol HoldModeDelegate: AnyObject {
    /// The trigger went down: start fresh (or close an open panel).
    func holdArmed()
    /// The trigger has been held for a moment with no keys yet.
    func holdShowPanel()
    func holdCanHandle(_ press: KeyPress) -> Bool
    func holdKey(_ press: KeyPress)
    func holdReleased(keysPressed: Int)
    func holdCancelled()
}

/// Turns the configured leader (modifier tap, modifier hold or shortcut) into panel events.
@Observable
final class TriggerManager {
    private(set) var mode: TriggerMode = .modifierTap
    private(set) var hasPermission = true
    private(set) var isTapRunning = false

    /// Tap and shortcut modes: toggle the panel.
    @ObservationIgnored var onTrigger: () -> Void = {}
    @ObservationIgnored weak var holdDelegate: HoldModeDelegate?

    @ObservationIgnored private let monitor = EventTapMonitor()
    @ObservationIgnored private var tapDetector = ModifierTapDetector(key: .rightCommand)
    @ObservationIgnored private var holdSession = ModifierHoldSession(key: .rightCommand)
    @ObservationIgnored private var showPanelTask: Task<Void, Never>?
    @ObservationIgnored private var permissionPoll: Task<Void, Never>?

    /// Delay before a held trigger shows the panel. Quick shortcuts like ⌘C never get there.
    static let holdShowDelay: Duration = .milliseconds(200)

    var needsPermission: Bool { mode.permissionName != nil && !hasPermission }

    init() {
        monitor.onEvent = { [weak self] event in
            self?.handle(event) ?? false
        }
        KeyboardShortcuts.onKeyDown(for: .activate) { [weak self] in
            guard let self, self.mode == .shortcut else { return }
            self.onTrigger()
        }
    }

    func configure(mode: TriggerMode, key: ModifierKey, doubleTap: Bool) {
        self.mode = mode
        tapDetector = ModifierTapDetector(key: key, requireDoubleTap: doubleTap)
        holdSession = ModifierHoldSession(key: key)
        switch mode {
        case .shortcut:
            stopTap()
            hasPermission = true
            KeyboardShortcuts.enable(.activate)
        case .modifierTap, .modifierHold:
            KeyboardShortcuts.disable(.activate)
            hasPermission = checkPermission()
            if !hasPermission { promptForPermission() }
            restartTap()
        }
    }

    // MARK: Events

    private func handle(_ event: KeyEvent) -> Bool {
        switch mode {
        case .shortcut:
            return false

        case .modifierTap:
            let detectorEvent: ModifierTapDetector.Event? = switch event {
            case let .flagsChanged(keyCode, flags, time): .flagsChanged(keyCode: keyCode, flags: flags, time: time)
            case let .keyDown(_, _, _, time): .keyDown(time: time)
            case let .mouseDown(time): .mouseDown(time: time)
            case .keyUp: nil
            }
            if let detectorEvent, tapDetector.handle(detectorEvent) { onTrigger() }
            return false

        case .modifierHold:
            let delegate = holdDelegate
            let decision = holdSession.handle(event) { delegate?.holdCanHandle($0) ?? false }
            switch decision.effect {
            case .none:
                break
            case .armed:
                delegate?.holdArmed()
                scheduleShowPanel()
            case .key(let press):
                showPanelTask?.cancel()
                delegate?.holdKey(press)
            case .released(let count):
                showPanelTask?.cancel()
                delegate?.holdReleased(keysPressed: count)
            case .cancel:
                showPanelTask?.cancel()
                delegate?.holdCancelled()
            }
            return decision.consume
        }
    }

    private func scheduleShowPanel() {
        showPanelTask?.cancel()
        showPanelTask = Task { [weak self] in
            try? await Task.sleep(for: Self.holdShowDelay)
            guard !Task.isCancelled, let self,
                  self.holdSession.isHeld, self.holdSession.isActive, self.holdSession.keysPressed == 0
            else { return }
            self.holdDelegate?.holdShowPanel()
        }
    }

    // MARK: Permissions

    private func checkPermission() -> Bool {
        switch mode {
        case .modifierTap: CGPreflightListenEventAccess()
        case .modifierHold: AXIsProcessTrusted()
        case .shortcut: true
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
        case .shortcut:
            break
        }
    }

    /// Prompts if possible and opens the matching privacy pane.
    func requestAccess() {
        promptForPermission()
        openPrivacySettings()
        refreshAccess()
    }

    func openPrivacySettings() {
        let pane = mode == .modifierHold ? "Privacy_Accessibility" : "Privacy_ListenEvent"
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") {
            NSWorkspace.shared.open(url)
        }
    }

    func refreshAccess() {
        guard mode != .shortcut else { return }
        let granted = checkPermission()
        guard granted != hasPermission || !isTapRunning else { return }
        hasPermission = granted
        restartTap()
    }

    // MARK: Tap lifecycle

    private func restartTap() {
        monitor.stop()
        // A listen-only tap can be created without permission but then gets no key events, so
        // only count it as running once permission is there.
        isTapRunning = hasPermission && monitor.start(mode: mode == .modifierHold ? .active : .listenOnly)
        if isTapRunning {
            permissionPoll?.cancel()
            permissionPoll = nil
        } else if permissionPoll == nil {
            // Keep checking until the user grants access in System Settings.
            permissionPoll = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(2))
                    guard let self, self.mode != .shortcut else { return }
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

    private func stopTap() {
        permissionPoll?.cancel()
        permissionPoll = nil
        showPanelTask?.cancel()
        monitor.stop()
        isTapRunning = false
    }
}
