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
    /// Hold mode shows only a small pill naming the current group, like Tinycast.
    var isPill = false
    /// Where content sits inside the (larger, transparent) panel window.
    var alignment: Alignment = .top
    /// Bumped on an unknown key to trigger a shake.
    var rejectCount = 0
    /// Symbol for the leader key, shown at the start of the breadcrumbs.
    var leaderSymbol = "command"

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
