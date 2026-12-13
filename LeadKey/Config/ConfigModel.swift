import Foundation

/// The kinds of leaf actions a node can perform.
nonisolated enum ActionKind: String, CaseIterable, Sendable {
    case app, url, folder, system, shortcut
}

nonisolated struct Action: Hashable, Sendable {
    var kind: ActionKind
    var value: String
}

nonisolated enum NodeContent: Hashable, Sendable {
    case action(Action)
    case group([Node])
}

/// One entry in the key tree: either an action or a group of further entries.
nonisolated struct Node: Hashable, Sendable, Identifiable {
    var key: String
    var label: String?
    var icon: String?
    var content: NodeContent

    var id: String { key }

    var isGroup: Bool {
        if case .group = content { return true }
        return false
    }

    var children: [Node] {
        if case .group(let nodes) = content { return nodes }
        return []
    }

    var action: Action? {
        if case .action(let action) = content { return action }
        return nil
    }

    /// Label shown in the UI. Falls back to something derived from the action.
    var displayLabel: String {
        if let label, !label.isEmpty { return label }
        switch content {
        case .group: return "Group"
        case .action(let action):
            switch action.kind {
            case .app:
                let name = (action.value as NSString).lastPathComponent
                return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
            case .url:
                return URL(string: action.value)?.host() ?? action.value
            case .folder:
                return (action.value as NSString).lastPathComponent
            case .system:
                return SystemAction.named(action.value)?.title ?? action.value
            case .shortcut:
                return action.value
            }
        }
    }

    /// All leaf actions below this node, depth-first.
    var allActions: [Action] {
        switch content {
        case .action(let action): [action]
        case .group(let nodes): nodes.flatMap(\.allActions)
        }
    }
}

/// A problem found while parsing the config. The offending node is skipped.
nonisolated struct ConfigIssue: Hashable, Sendable, Identifiable {
    var path: [String]
    var message: String

    var id: String { pathDescription + message }

    var pathDescription: String {
        path.isEmpty ? "(root)" : path.joined(separator: " › ")
    }
}
