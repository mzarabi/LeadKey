import Observation
import SwiftUI

/// What the panel is showing: where in the key tree we are and whether the cheatsheet is open.
@Observable
final class PanelState {
    let config: ConfigStore

    /// Keys pressed so far. Nodes are looked up from the live config each time, so a reload
    /// while the panel is open never leaves stale data on screen.
    var pathKeys: [String] = []
    var showCheatsheet = false
    /// Where content sits inside the (larger, transparent) panel window.
    var alignment: Alignment = .top
    /// Bumped on an unknown key to trigger a shake.
    var rejectCount = 0
    /// Symbol for the leader key, shown at the start of the breadcrumbs.
    var leaderSymbol = "command"
    /// Hold-type-release search: what's been typed once it stopped being a path in the tree.
    var query = "" {
        didSet { if query != oldValue { selectedIndex = 0 } }
    }
    /// The highlighted search result, moved with ↑↓ or Tab. It runs on release.
    var selectedIndex = 0

    var isSearching: Bool { !query.isEmpty }

    /// Drives the content's appear/disappear transition. The window is ordered in before this
    /// turns on and ordered out after it turns off, so both directions are visible.
    var isShown = false

    enum Mode: Hashable { case pill, cheatsheet, search }

    /// Which view the panel shows; switching animates.
    var mode: Mode {
        isSearching ? .search : showCheatsheet ? .cheatsheet : .pill
    }

    var selectedResult: SearchResult? {
        let results = results
        return results.indices.contains(selectedIndex) ? results[selectedIndex] : results.first
    }

    /// Moves a selection by `delta`, wrapping around both ends.
    nonisolated static func step(_ index: Int, by delta: Int, count: Int) -> Int {
        guard count > 0 else { return 0 }
        return ((index + delta) % count + count) % count
    }

    /// Best matches for `query`; the first one runs when the leader is released.
    var results: [SearchResult] {
        guard isSearching else { return [] }
        return SearchIndex.results(
            for: query,
            nodes: config.nodes,
            apps: AppCatalog.shared.apps,
            boosts: SearchHistory.shared.boosts(for: query)
        )
    }

    init(config: ConfigStore) {
        self.config = config
    }

    /// The groups we've navigated into, in order.
    var path: [Node] {
        var nodes: [Node] = []
        var level = config.nodes
        for key in pathKeys {
            guard let node = level.first(where: { $0.key == key }), node.isGroup else { break }
            nodes.append(node)
            level = node.children
        }
        return nodes
    }

    var items: [Node] {
        path.last?.children ?? config.nodes
    }
}
