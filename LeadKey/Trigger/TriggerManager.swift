import AppKit
import KeyboardShortcuts
import Observation

extension KeyboardShortcuts.Name {
    static let activate = Self("activate")
}

nonisolated enum TriggerMode: String, CaseIterable, Identifiable, Sendable {
    case modifierTap, shortcut
    var id: String { rawValue }
}

/// Fires `onTrigger` when the leader key is used: either a lone-modifier tap (via an event tap)
/// or a regular key combination (via KeyboardShortcuts).
@Observable
final class TriggerManager {
    private(set) var hasInputMonitoringAccess = CGPreflightListenEventAccess()
    private(set) var isTapRunning = false
    private(set) var mode: TriggerMode = .modifierTap

    @ObservationIgnored var onTrigger: () -> Void = {}

    @ObservationIgnored private let monitor = EventTapMonitor()
    @ObservationIgnored private var detector = ModifierTapDetector(key: .rightCommand)
    @ObservationIgnored private var permissionPoll: Task<Void, Never>?

    /// A tap can be created without permission but then receives no key events, so the
    /// permission check (not the tap) is what decides whether the leader actually works.
    var needsPermission: Bool { mode == .modifierTap && !hasInputMonitoringAccess }

    init() {
        monitor.onEvent = { [weak self] event in
            guard let self, self.detector.handle(event) else { return }
            self.onTrigger()
        }
        KeyboardShortcuts.onKeyDown(for: .activate) { [weak self] in
            guard let self, self.mode == .shortcut else { return }
            self.onTrigger()
        }
    }

    func configure(mode: TriggerMode, key: ModifierKey, doubleTap: Bool) {
        self.mode = mode
        switch mode {
        case .shortcut:
            stopTap()
            KeyboardShortcuts.enable(.activate)
        case .modifierTap:
            KeyboardShortcuts.disable(.activate)
            detector = ModifierTapDetector(key: key, requireDoubleTap: doubleTap)
            startTap()
        }
    }

    /// Shows the system prompt (first time only) and opens the Input Monitoring privacy pane.
    func requestAccess() {
        if !CGRequestListenEventAccess() {
            openPrivacySettings()
        }
        refreshAccess()
    }

    func openPrivacySettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!
        NSWorkspace.shared.open(url)
    }

    func refreshAccess() {
        let granted = CGPreflightListenEventAccess()
        guard granted != hasInputMonitoringAccess || (mode == .modifierTap && !isTapRunning) else { return }
        hasInputMonitoringAccess = granted
        if mode == .modifierTap { restartTap() }
    }

    private func startTap() {
        hasInputMonitoringAccess = CGPreflightListenEventAccess()
        if !hasInputMonitoringAccess {
            // Shows the system prompt the first time; later calls do nothing.
            CGRequestListenEventAccess()
        }
        restartTap()
    }

    private func restartTap() {
        monitor.stop()
        isTapRunning = hasInputMonitoringAccess && monitor.start()
        if isTapRunning {
            permissionPoll?.cancel()
            permissionPoll = nil
        } else if permissionPoll == nil {
            // Keep checking until the user grants access in System Settings.
            permissionPoll = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(2))
                    guard let self, self.mode == .modifierTap else { return }
                    if CGPreflightListenEventAccess() {
                        self.permissionPoll = nil
                        self.hasInputMonitoringAccess = true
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
        monitor.stop()
        isTapRunning = false
    }
}
