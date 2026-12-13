import AppKit
import ApplicationServices
import Observation

nonisolated enum TriggerMode: String, CaseIterable, Identifiable, Sendable {
    /// Tap a modifier on its own, then type in the panel. Needs Input Monitoring.
    case modifierTap
    /// Hold a modifier and type the sequence while holding it. Needs Accessibility.
    case modifierHold

    var id: String { rawValue }

    var permissionName: String {
        switch self {
        case .modifierTap: "Input Monitoring"
        case .modifierHold: "Accessibility"
        }
    }
}

/// Receives hold-mode events. Implemented by the panel controller.
protocol HoldModeDelegate: AnyObject {
    /// The trigger went down: start fresh (or close an open panel).
    func holdArmed()
    func holdCanHandle(_ press: KeyPress) -> Bool
    func holdKey(_ press: KeyPress)
    func holdReleased(keysPressed: Int)
    func holdCancelled()
}

/// Turns the configured leader (modifier tap or modifier hold) into panel events.
@Observable
final class TriggerManager {
    private(set) var mode: TriggerMode = .modifierTap
    private(set) var hasPermission = true
    private(set) var isTapRunning = false

    /// Tap mode: toggle the panel.
    @ObservationIgnored var onTrigger: () -> Void = {}
    @ObservationIgnored weak var holdDelegate: HoldModeDelegate?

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

    func configure(mode: TriggerMode, key: ModifierKey, doubleTap: Bool) {
        self.mode = mode
        tapDetector = ModifierTapDetector(key: key, requireDoubleTap: doubleTap)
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
            case .key(let press):
                delegate?.holdKey(press)
            case .released(let count):
                delegate?.holdReleased(keysPressed: count)
            case .cancel:
                delegate?.holdCancelled()
            }
            return decision.consume
        }
    }

    // MARK: Permissions

    private func checkPermission() -> Bool {
        switch mode {
        case .modifierTap: CGPreflightListenEventAccess()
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
