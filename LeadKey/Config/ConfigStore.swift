import AppKit
import Observation

/// Owns the loaded key tree and keeps it in sync with the YAML file on disk.
@Observable
final class ConfigStore {
    static let defaultURL = FileManager.default.homeDirectoryForCurrentUser
        .appending(path: ".config/leadkey/config.yaml")

    private(set) var url: URL
    private(set) var nodes: [Node] = []
    private(set) var issues: [ConfigIssue] = []
    private(set) var loadError: String?
    private(set) var lastLoaded: Date?

    @ObservationIgnored private var watcher: FileWatcher?

    var hasProblems: Bool { loadError != nil || !issues.isEmpty }

    init(url: URL) {
        self.url = url
    }

    /// Creates the file from the bundled starter config if needed, loads it and starts watching.
    func start() {
        ensureFileExists()
        reload()
        watcher = FileWatcher(url: url) { [weak self] in self?.reload() }
    }

    func setURL(_ newURL: URL) {
        guard newURL != url else { return }
        url = newURL
        commentsBackedUp = false
        start()
    }

    func reload() {
        reload(retryIfEmpty: true)
    }

    private func reload(retryIfEmpty: Bool) {
        do {
            let text = try String(contentsOf: url, encoding: .utf8)
            // An editor that truncates before writing can leave the file empty for a moment.
            // Don't wipe a good tree for that; look again shortly.
            if retryIfEmpty, !nodes.isEmpty, text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                    self?.reload(retryIfEmpty: false)
                }
                return
            }
            let result = try ConfigParser.parse(text)
            nodes = result.nodes
            issues = result.issues
            loadError = nil
        } catch {
            // Keep the last good tree so a typo mid-edit doesn't empty the panel.
            loadError = error.localizedDescription
        }
        lastLoaded = .now
    }

    /// Set when a save copied a commented file to `backupURL`, until dismissed.
    var commentsBackedUp = false

    /// Where the file is copied before a save would drop its comments: `config.yaml.bak`.
    var backupURL: URL { url.appendingPathExtension("bak") }

    /// Writes the tree to the YAML file. The file watcher reloads it afterwards, which is a no-op.
    /// The writer can't keep comments, so if the file has any it's first copied to `backupURL`.
    /// After the save the file has none, so later saves leave that backup alone.
    func save(_ newNodes: [Node]) throws {
        let text = try ConfigWriter.yaml(for: newNodes)
        // Write through a symlink (dotfile managers) instead of replacing it with a plain file.
        let target = url.resolvingSymlinksInPath()
        if FileManager.default.fileExists(atPath: target.path) {
            // Never overwrite a file we couldn't read: that would silently drop its contents.
            let current = try String(contentsOf: target, encoding: .utf8)
            // A file with errors isn't what's in memory, so back it up even without comments.
            if loadError != nil || ConfigWriter.hasUserComments(current) {
                try backUp(current)
                commentsBackedUp = true
            }
        }
        try text.write(to: target, atomically: true, encoding: .utf8)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: target.path)
        nodes = newNodes
        issues = []
        loadError = nil
    }

    /// Copies `text` to `backupURL`, first moving an earlier backup aside so it isn't lost.
    private func backUp(_ text: String) throws {
        let fm = FileManager.default
        if fm.fileExists(atPath: backupURL.path) {
            let stamp = Int(Date.now.timeIntervalSince1970)
            let older = url.appendingPathExtension("\(stamp).bak")
            try? fm.removeItem(at: older)
            try fm.moveItem(at: backupURL, to: older)
        }
        try text.write(to: backupURL, atomically: true, encoding: .utf8)
        try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: backupURL.path)
    }

    func revealInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func revealBackupInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([backupURL])
    }

    func openInEditor() {
        let textEdit = URL(filePath: "/System/Applications/TextEdit.app")
        let editor = NSWorkspace.shared.urlForApplication(toOpen: url) ?? textEdit
        NSWorkspace.shared.open([url], withApplicationAt: editor, configuration: NSWorkspace.OpenConfiguration())
    }

    private func ensureFileExists() {
        let fm = FileManager.default
        guard !fm.fileExists(atPath: url.path) else { return }
        do {
            try fm.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o700]
            )
            if let starter = Bundle.main.url(forResource: "DefaultConfig", withExtension: "yaml") {
                try fm.copyItem(at: starter, to: url)
            } else {
                try Data().write(to: url)
            }
            try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        } catch {
            loadError = "Couldn't create \(url.path): \(error.localizedDescription)"
        }
    }
}
