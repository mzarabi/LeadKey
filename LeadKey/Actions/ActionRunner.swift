import AppKit

/// Performs leaf actions.
enum ActionRunner {
    /// - Parameter activate: `false` opens apps and URLs in the background (used for sticky mode,
    ///   so the panel keeps focus).
    /// - Parameter sameApp: when set, an app that's already in front is hidden or has its
    ///   windows cycled instead (see `AppToggle`). Only applies when `activate` is `true`.
    static func run(_ action: Action, activate: Bool = true, sameApp: SameAppBehavior? = nil) {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = activate

        switch action.kind {
        case .app:
            guard let url = AppResolver.url(for: action.value) else {
                Notifier.post(title: "App not found", body: action.value)
                return
            }
            if activate, let sameApp, AppToggle.perform(appAt: url, behavior: sameApp) {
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

        case .command:
            CommandRunner.run(action.value)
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

/// Runs shell commands in the user's shell with their login environment, so `PATH` from their
/// shell profile applies. The environment comes from `ShellEnvironment` when it's ready, which
/// skips loading the profile each time; otherwise a login shell is started.
nonisolated enum CommandRunner {
    static func run(_ command: String) {
        let process = Process()
        process.executableURL = URL(filePath: ShellEnvironment.shell)
        if let environment = ShellEnvironment.shared.environment {
            process.arguments = ["-c", command]
            process.environment = environment
        } else {
            process.arguments = ["-l", "-c", command]
        }
        process.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        let stderr = Pipe()
        process.standardError = stderr

        do {
            try process.run()
        } catch {
            Notifier.post(title: "Couldn't run command", body: error.localizedDescription)
            return
        }

        // Drain stderr off the main thread so a chatty command can't fill the pipe and block.
        DispatchQueue.global(qos: .utility).async {
            let data = stderr.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus != 0 else { return }
            let output = String(decoding: data, as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            Notifier.post(
                title: "Command failed (exit \(process.terminationStatus))",
                body: output.isEmpty ? command : String(output.suffix(500))
            )
        }
    }
}
