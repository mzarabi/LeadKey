import Foundation
import Synchronization

/// The environment of the user's login shell, captured once so `command:` actions don't load the
/// shell profile on every press (often a few hundred milliseconds with a busy `.zprofile`).
///
/// Captured at launch and again on a manual reload. Until the first capture finishes, or if it
/// fails, commands start a login shell as before.
nonisolated final class ShellEnvironment: Sendable {
    static let shared = ShellEnvironment()

    private let cached = Mutex<[String: String]?>(nil)

    /// The captured environment, or `nil` if it isn't available.
    var environment: [String: String]? { cached.withLock { $0 } }

    static var shell: String { ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh" }

    /// Captures the environment in the background. A failed capture keeps the previous one.
    func refresh() {
        DispatchQueue.global(qos: .utility).async {
            guard let environment = Self.capture() else { return }
            self.cached.withLock { $0 = environment }
        }
    }

    // MARK: Capture

    /// Printed before `env` so anything a profile writes to stdout can be skipped.
    static let marker = "__LEADKEY_ENV__"

    /// Runs the login shell once and reads its environment. Blocks for up to `timeout`.
    static func capture(timeout: TimeInterval = 10) -> [String: String]? {
        let process = Process()
        process.executableURL = URL(filePath: shell)
        // /usr/bin/printf and env rather than builtins, so this works the same in zsh, bash and fish.
        process.arguments = ["-l", "-c", "/usr/bin/printf '\\0\(marker)\\0'; /usr/bin/env -0"]
        process.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let stdout = Pipe()
        process.standardOutput = stdout

        do {
            try process.run()
        } catch {
            return nil
        }

        // Read concurrently so a large environment can't fill the pipe. The read only ends when
        // every writer closes stdout, and a profile might leave a background job holding it, so
        // wait with a deadline instead of reading on this thread.
        let output = Mutex(Data())
        let readDone = DispatchSemaphore(value: 0)
        DispatchQueue.global(qos: .utility).async {
            let data = stdout.fileHandleForReading.readDataToEndOfFile()
            output.withLock { $0 = data }
            readDone.signal()
        }
        guard readDone.wait(timeout: .now() + timeout) == .success else {
            if process.isRunning { process.terminate() }
            return nil
        }
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return nil }
        return parse(output.withLock { $0 })
    }

    /// Parses `env -0` output that follows the NUL-delimited marker.
    static func parse(_ data: Data) -> [String: String]? {
        let fields = data.split(separator: 0, omittingEmptySubsequences: false)
        let marker = Data(Self.marker.utf8)
        guard let start = fields.firstIndex(where: { $0.elementsEqual(marker) }) else { return nil }

        var environment: [String: String] = [:]
        for field in fields[(start + 1)...] where !field.isEmpty {
            let entry = String(decoding: field, as: UTF8.self)
            guard let equals = entry.firstIndex(of: "="), equals != entry.startIndex else { continue }
            environment[String(entry[..<equals])] = String(entry[entry.index(after: equals)...])
        }
        // Describe the capturing shell, not the one that will run the command.
        for name in ["_", "SHLVL", "PWD", "OLDPWD"] { environment[name] = nil }
        return environment.isEmpty ? nil : environment
    }
}
