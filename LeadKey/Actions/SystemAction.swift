import AppKit

/// Built-in system actions, bound with `system: <id>` in the config.
nonisolated enum SystemAction: String, CaseIterable, Identifiable, Sendable {
    case lock
    case sleep
    case displaySleep = "display-sleep"
    case screenSaver = "screensaver"
    case darkMode = "dark-mode"
    case mute
    case volumeUp = "volume-up"
    case volumeDown = "volume-down"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .lock: "Lock screen"
        case .sleep: "Sleep"
        case .displaySleep: "Sleep display"
        case .screenSaver: "Start screen saver"
        case .darkMode: "Toggle dark mode"
        case .mute: "Mute / unmute"
        case .volumeUp: "Volume up"
        case .volumeDown: "Volume down"
        }
    }

    var symbol: String {
        switch self {
        case .lock: "lock.fill"
        case .sleep: "moon.zzz.fill"
        case .displaySleep: "display"
        case .screenSaver: "sparkles.tv"
        case .darkMode: "circle.lefthalf.filled"
        case .mute: "speaker.slash.fill"
        case .volumeUp: "speaker.wave.3.fill"
        case .volumeDown: "speaker.wave.1.fill"
        }
    }

    static func named(_ value: String) -> SystemAction? {
        SystemAction(rawValue: value.trimmingCharacters(in: .whitespaces).lowercased())
    }

    /// The ids, for error messages.
    static var idList: String { allCases.map(\.rawValue).joined(separator: ", ") }

    func run() {
        switch self {
        case .lock:
            if !Self.lockWithLoginFramework() {
                Self.script("tell application \"System Events\" to keystroke \"q\" using {control down, command down}")
            }
        case .sleep: ToolRunner.run("/usr/bin/pmset", ["sleepnow"])
        case .displaySleep: ToolRunner.run("/usr/bin/pmset", ["displaysleepnow"])
        case .screenSaver: ToolRunner.run("/usr/bin/open", ["-a", "ScreenSaverEngine"])
        case .darkMode:
            Self.script("tell application \"System Events\" to tell appearance preferences to set dark mode to not dark mode")
        case .mute:
            Self.script("set volume output muted (not (output muted of (get volume settings)))")
        case .volumeUp:
            Self.script("set volume output volume ((output volume of (get volume settings)) + \(Self.volumeStep))")
        case .volumeDown:
            Self.script("set volume output volume ((output volume of (get volume settings)) - \(Self.volumeStep))")
        }
    }

    /// Matches one press of the volume keys: 100 points over 16 steps.
    private static let volumeStep = 6

    /// `SACLockScreenImmediate` is what the Lock Screen menu item calls. It's private, so it's
    /// looked up at runtime and the keyboard shortcut is the fallback.
    private static func lockWithLoginFramework() -> Bool {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/login.framework/login", RTLD_LAZY),
              let symbol = dlsym(handle, "SACLockScreenImmediate") else { return false }
        typealias Lock = @convention(c) () -> Int32
        _ = unsafeBitCast(symbol, to: Lock.self)()
        return true
    }

    private static func script(_ source: String) { ToolRunner.run("/usr/bin/osascript", ["-e", source]) }
}

/// Runs a helper tool in the background and posts a notification if it fails.
nonisolated enum ToolRunner {
    /// How long a helper may run before it's stopped, so a hung one can't pile up threads.
    static let defaultTimeout: TimeInterval = 30

    /// Stops `process` after `seconds` if it's still running.
    static func terminate(_ process: Process, after seconds: TimeInterval) {
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + seconds) {
            if process.isRunning { process.terminate() }
        }
    }

    static func run(
        _ path: String,
        _ arguments: [String],
        failureTitle: String = "System action failed",
        timeout: TimeInterval = defaultTimeout
    ) {
        let process = Process()
        process.executableURL = URL(filePath: path)
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        let stderr = Pipe()
        process.standardError = stderr
        do { try process.run() } catch {
            Notifier.post(title: "Couldn't run \(URL(filePath: path).lastPathComponent)", body: error.localizedDescription)
            return
        }
        terminate(process, after: timeout)
        // Drain stderr off the main thread so a chatty tool can't fill the pipe and block.
        DispatchQueue.global(qos: .utility).async {
            let data = stderr.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus != 0 else { return }
            let output = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            // Tool output can be anything, and notifications show on the lock screen. Keep it short
            // and to one line.
            let oneLine = output.split(whereSeparator: \.isNewline).last.map(String.init) ?? ""
            Notifier.post(title: failureTitle, body: String(oneLine.suffix(200)))
        }
    }
}
