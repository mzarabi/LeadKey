import AppKit
import SwiftUI

nonisolated struct AppEntry: Identifiable, Hashable, Sendable {
    let path: String
    let name: String
    var id: String { path }
}

/// Installed apps from the standard application folders, scanned once in the background.
@Observable
final class AppCatalog {
    static let shared = AppCatalog()

    private(set) var apps: [AppEntry] = []
    private(set) var isLoaded = false
    @ObservationIgnored private var loading: Task<Void, Never>?

    func load() {
        guard !isLoaded, loading == nil else { return }
        loading = Task {
            let apps = await Task.detached(priority: .userInitiated) { Self.scan() }.value
            self.apps = apps
            self.isLoaded = true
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
            fm.homeDirectoryForCurrentUser.appending(path: "Applications").path,
        ]
        // Apps that live outside the usual folders.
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
                    // One level of folders, e.g. /Applications/Setapp/*.app
                    nested.filter { $0.pathExtension == "app" }.forEach(add)
                }
            }
        }
        extras.filter { fm.fileExists(atPath: $0) }.forEach { add(URL(filePath: $0)) }
        return entries.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
