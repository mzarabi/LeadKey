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
        do {
            let text = try String(contentsOf: url, encoding: .utf8)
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
        if let current = try? String(contentsOf: url, encoding: .utf8),
           ConfigWriter.hasUserComments(current) {
            try current.write(to: backupURL, atomically: true, encoding: .utf8)
            commentsBackedUp = true
        }
        try text.write(to: url, atomically: true, encoding: .utf8)
        nodes = newNodes
        issues = []
        loadError = nil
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
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            if let starter = Bundle.main.url(forResource: "DefaultConfig", withExtension: "yaml") {
                try fm.copyItem(at: starter, to: url)
            } else {
                try Data().write(to: url)
            }
        } catch {
            loadError = "Couldn't create \(url.path): \(error.localizedDescription)"
        }
    }
}
