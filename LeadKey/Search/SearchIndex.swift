import Foundation

nonisolated struct SearchResult: Identifiable, Hashable, Sendable {
    var id: String
    var title: String
    var subtitle: String
    var node: Node
    var score: Int
    var isFromConfig: Bool
    /// Identifies the target rather than where it came from (an app's resolved path, or the
    /// action's kind and value), so search history carries over when an app moves into the config.
    var itemKey: String
    /// The keys that run it without searching, empty for an app that has none.
    var keys: [String] = []

    var action: Action? { node.action }
}

enum SearchIndex {
    /// Config actions first among equals, then installed apps and System Settings pages that aren't
    /// already in the config.
    /// - Parameter appPath: resolves an `app:` value to a path, to skip installed apps the
    ///   config already has. Defaults to `AppResolver`.
    static func results(
        for query: String,
        nodes: [Node],
        apps: [AppEntry],
        panes: [SettingsPane] = [],
        limit: Int = 6,
        appPath: (String) -> String? = { AppResolver.url(for: $0)?.path },
        boosts: [String: Int] = [:]
    ) -> [SearchResult] {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return [] }
        var results: [SearchResult] = []
        var configApps: Set<String> = []
        var configURLs: Set<String> = []

        func walk(_ level: [Node], keys: [String], labels: [String]) {
            for node in level {
                switch node.content {
                case .group(let children):
                    walk(children, keys: keys + [node.key], labels: labels + [node.displayLabel])
                case .action(let action):
                    var itemKey = "\(action.kind.rawValue):\(action.value)"
                    if action.kind == .app, let path = appPath(action.value) {
                        itemKey = "app:" + canonical(path)
                        configApps.insert(canonical(path))
                    }
                    if action.kind == .url { configURLs.insert(action.value) }
                    let title = node.displayLabel
                    let full = (labels + [title]).joined(separator: " › ")
                    let byTitle = FuzzyMatcher.score(query, in: title)
                    let byPath = labels.isEmpty ? nil : FuzzyMatcher.score(query, in: full).map { $0 - 2 }
                    guard let score = [byTitle, byPath].compactMap({ $0 }).max() else { continue }
                    results.append(SearchResult(
                        id: "config:" + (keys + [node.key]).joined(separator: "\u{1F}"),
                        title: title,
                        subtitle: action.kind == .app ? "Application" : labels.isEmpty ? "LeadKey" : labels.joined(separator: " › "),
                        node: node,
                        score: score + 2 + (boosts[itemKey] ?? 0),
                        isFromConfig: true,
                        itemKey: itemKey,
                        keys: keys + [node.key]
                    ))
                }
            }
        }
        walk(nodes, keys: [], labels: [])

        for app in apps {
            guard let score = FuzzyMatcher.score(query, in: app.name),
                  !configApps.contains(canonical(app.path)) else { continue }
            let itemKey = "app:" + canonical(app.path)
            results.append(SearchResult(
                id: "app:" + app.path,
                title: app.name,
                subtitle: "Application",
                node: Node(key: "", label: app.name, content: .action(Action(kind: .app, value: app.path))),
                score: score + (boosts[itemKey] ?? 0),
                isFromConfig: false,
                itemKey: itemKey
            ))
        }

        results += paneResults(for: query, panes: panes, excluding: configURLs, boosts: boosts)

        return Array(results.sorted {
            if $0.score != $1.score { return $0.score > $1.score }
            if $0.isFromConfig != $1.isFromConfig { return $0.isFromConfig }
            return $0.title.localizedStandardCompare($1.title) == .orderedAscending
        }.prefix(limit))
    }

    private static func paneResults(
        for query: String, panes: [SettingsPane], excluding configURLs: Set<String>, boosts: [String: Int]
    ) -> [SearchResult] {
        panes.compactMap { pane in
            guard let score = FuzzyMatcher.score(query, in: pane.name), !configURLs.contains(pane.url) else { return nil }
            let itemKey = "url:" + pane.url
            return SearchResult(
                id: "pane:" + pane.id,
                title: pane.name,
                subtitle: "System Settings",
                node: Node(key: "", label: pane.name, icon: "gearshape", content: .action(Action(kind: .url, value: pane.url))),
                // An app wins over a page that matches just as well.
                score: score - 1 + (boosts[itemKey] ?? 0),
                isFromConfig: false,
                itemKey: itemKey
            )
        }
    }

    /// Resolving symlinks hits the filesystem, and every search resolves every installed app,
    /// so remember the answers. App locations don't change while the app runs.
    private static var canonicalCache: [String: String] = [:]

    private static func canonical(_ path: String) -> String {
        if let cached = canonicalCache[path] { return cached }
        let resolved = URL(filePath: path).standardizedFileURL.resolvingSymlinksInPath().path
        canonicalCache[path] = resolved
        return resolved
    }
}

/// What the keys typed during a hold mean, decided when the leader is released.
nonisolated enum HoldResolution: Equatable, Sendable {
    case empty
    case group([String])
    /// An exact path ending on an action. `path` includes the action's own key.
    case action(Node, path: [String])
    case search(String)

    static func resolve(_ typed: [String], nodes: [Node]) -> HoldResolution {
        guard !typed.isEmpty else { return .empty }
        var level = nodes
        for (index, key) in typed.enumerated() {
            guard let node = level.first(where: { $0.key == key }) else { break }
            switch node.content {
            case .group(let children):
                level = children
                if index == typed.count - 1 { return .group(typed) }
            case .action:
                if index == typed.count - 1 { return .action(node, path: typed) }
                return .search(typed.joined())
            }
        }
        return .search(typed.joined())
    }
}
