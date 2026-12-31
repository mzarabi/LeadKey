import Foundation

/// The apps offered for a free key, best guess first.
nonisolated enum AppSuggestions {
    /// Apps starting with the key's letter, the ones you search for most first, then running apps.
    /// - Parameters:
    ///   - assigned: paths of apps that already have a key, which are left out.
    ///   - picks: how often each search result was run, by `SearchResult.itemKey`.
    static func order(
        for key: String, apps: [AppEntry], running: [AppEntry], assigned: Set<String>, picks: [String: Int], limit: Int = 8
    ) -> [AppEntry] {
        let taken = Set(assigned.map(canonical))
        let matching = apps
            .filter { $0.name.lowercased().hasPrefix(key.lowercased()) }
            .map { (app: $0, picks: picks["app:" + canonical($0.path)] ?? 0) }
        let often = matching.filter { $0.picks > 0 }.sorted { $0.picks > $1.picks }.map(\.app)
        let others = matching.filter { $0.picks == 0 }.map(\.app)

        var seen = taken
        return Array((often + others + running).filter { seen.insert(canonical($0.path)).inserted }.prefix(limit))
    }

    private static func canonical(_ path: String) -> String {
        URL(filePath: path).standardizedFileURL.resolvingSymlinksInPath().path
    }
}
