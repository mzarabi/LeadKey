import AppKit

nonisolated struct AppHistory<ID: Equatable>: Equatable {
    private(set) var current: ID?
    private(set) var previous: ID?

    mutating func record(_ id: ID) {
        guard id != current else { return }
        previous = current
        current = id
    }
}

/// Watches which app is in front. LeadKey itself and background-only apps never count, so the
/// panel and Settings don't become the "last app".
@MainActor
final class AppTracker {
    private var history = AppHistory<pid_t>()
    private var observer: NSObjectProtocol?

    func start() {
        guard observer == nil else { return }
        if let app = NSWorkspace.shared.frontmostApplication { record(app) }
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            MainActor.assumeIsolated { self?.record(app) }
        }
    }

    private func record(_ app: NSRunningApplication) {
        guard app.activationPolicy == .regular, app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
        history.record(app.processIdentifier)
    }

    @discardableResult
    func activatePrevious() -> Bool {
        guard let pid = history.previous, let app = NSRunningApplication(processIdentifier: pid), !app.isTerminated else { return false }
        return app.activate()
    }
}
