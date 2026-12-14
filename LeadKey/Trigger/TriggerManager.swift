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
            case .released:
                delegate?.holdReleased()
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
