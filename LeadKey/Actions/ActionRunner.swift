import AppKit

enum ActionRunner {
    /// - Parameter activate: `false` opens apps and URLs in the background (used for sticky mode,
    ///   so the panel keeps focus).
    /// - Parameter sameApp: when set, an app that's already in front is hidden or has its
    ///   windows cycled instead (see `AppToggle`). Only applies when `activate` is `true`.
    static func run(_ action: Action, activate: Bool = true, sameApp: SameAppBehavior? = nil, instantSpaces: Bool = false) {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = activate

        switch action.kind {
        case .app:
            guard let url = AppResolver.url(for: action.value) else {
                Notifier.post(title: "App not found", body: action.value)
                return
            }
            if activate, let sameApp, AppToggle.perform(appAt: url, behavior: sameApp, instantSpaces: instantSpaces) {
                return
            }
            NSWorkspace.shared.openApplication(at: url, configuration: configuration)

        case .url:
            guard let url = URL(string: action.value), url.scheme != nil else {
                Notifier.post(title: "Invalid URL", body: action.value)
                return
            }
            NSWorkspace.shared.open(url, configuration: configuration)

        case .folder:
            let url = URL(filePath: expandTilde(action.value))
            guard FileManager.default.fileExists(atPath: url.path) else {
                Notifier.post(title: "Folder not found", body: action.value)
                return
            }
            NSWorkspace.shared.open(url, configuration: configuration)

        case .system:
            guard let system = SystemAction.named(action.value) else {
                Notifier.post(title: "Unknown system action", body: action.value)
                return
            }
            system.run()

        case .shortcut:
            ToolRunner.run("/usr/bin/shortcuts", ["run", action.value], failureTitle: "Shortcut failed")
        }
    }
}

/// Turns an `app:` value into an application URL.
/// Accepts a path (`/Applications/Foo.app`, `~/Applications/Foo.app`), a bundle identifier
/// (`com.apple.Safari`) or a bare app name (`Safari`).
enum AppResolver {
    static func url(for value: String) -> URL? {
        let fm = FileManager.default
        if value.contains("/") {
            let path = expandTilde(value)
            return fm.fileExists(atPath: path) ? URL(filePath: path).resolvingSymlinksInPath() : nil
        }
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: value) {
            return url
        }
        let name = value.hasSuffix(".app") ? value : value + ".app"
        let folders = [
            "/Applications",
            "/System/Applications",
            "/System/Applications/Utilities",
            "/Applications/Utilities",
            expandTilde("~/Applications"),
        ]
        return folders
            .map { URL(filePath: $0).appending(path: name) }
            .first { fm.fileExists(atPath: $0.path) }?
            .resolvingSymlinksInPath()
    }
}

nonisolated func expandTilde(_ path: String) -> String {
    (path as NSString).expandingTildeInPath
}
