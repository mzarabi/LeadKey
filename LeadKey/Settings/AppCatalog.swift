import AppKit
import SwiftUI

nonisolated struct AppEntry: Identifiable, Hashable, Sendable {
    let path: String
    let name: String
    var id: String { path }
}

@Observable
final class AppCatalog {
    static let shared = AppCatalog()

    private(set) var apps: [AppEntry] = []
    private(set) var panes: [SettingsPane] = []
    private(set) var isLoaded = false
    @ObservationIgnored private var loading: Task<Void, Never>?

    /// Scans for apps. Called each time the panel or picker opens, so a freshly installed app
    /// shows up. The previous list stays in place until the new scan finishes.
    func load() {
        guard loading == nil else { return }
        loading = Task {
            let apps = await Task.detached(priority: .userInitiated) { Self.scan() }.value
            if apps != self.apps { self.apps = apps }
            self.isLoaded = true
            // Only a macOS update changes these, and it restarts the app. Read after the apps, so
            // they don't wait for it.
            if self.panes.isEmpty {
                self.panes = await Task.detached(priority: .userInitiated) { SettingsPanes.scan() }.value
            }
            self.loading = nil
        }
    }

    /// A display name without a trailing ".app", which Finder shows for some bundles.
    nonisolated static func cleanName(_ name: String) -> String {
        name.hasSuffix(".app") ? String(name.dropLast(4)) : name
    }

    nonisolated private static func scan() -> [AppEntry] {
        let fm = FileManager.default
        let roots = [
            "/Applications",
            "/Applications/Utilities",
            "/System/Applications",
            "/System/Applications/Utilities",
            // Keychain Access, Directory Utility, Wireless Diagnostics and a few more.
            "/System/Library/CoreServices/Applications",
            fm.homeDirectoryForCurrentUser.appending(path: "Applications").path,
        ]
        let extras = ["/System/Library/CoreServices/Finder.app"]
        var seen: Set<String> = []
        var entries: [AppEntry] = []

        func add(_ url: URL) {
            let resolved = url.resolvingSymlinksInPath()
            // Safari and other cryptex apps appear twice: as a symlink and at their real path.
            guard seen.insert(resolved.path).inserted else { return }
            let name = Self.cleanName(fm.displayName(atPath: url.path))
            entries.append(AppEntry(path: url.standardizedFileURL.path, name: name))
        }

        for root in roots {
            let rootURL = URL(filePath: root).standardizedFileURL
            guard let items = try? fm.contentsOfDirectory(at: rootURL, includingPropertiesForKeys: nil) else { continue }
            for item in items {
                if item.pathExtension == "app" {
                    add(item)
                } else if (try? item.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true,
                          let nested = try? fm.contentsOfDirectory(at: item, includingPropertiesForKeys: nil) {
                    nested.filter { $0.pathExtension == "app" }.forEach(add)
                }
            }
        }
        extras.filter { fm.fileExists(atPath: $0) }.forEach { add(URL(filePath: $0)) }
        return entries.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
