import Foundation
import Yams

/// Serializes the key tree back to YAML in the same shape `ConfigParser` reads.
/// Field order is stable (`key`, `label`, `icon`, then the action or `group`) so diffs stay small.
nonisolated enum ConfigWriter {
    static let header = """
        # LeadKey config. Edited from LeadKey Settings › Keys, but hand edits work too
        # and reload automatically. Each item has a one-character `key` and exactly one of
        # `app`, `url`, `command`, `folder` or `group`; `label` and `icon` are optional.

        """

    static func yaml(for nodes: [Node]) throws -> String {
        guard !nodes.isEmpty else { return header + "[]\n" }
        return header + (try Yams.serialize(node: sequence(nodes), indent: 2, width: -1, allowUnicode: true))
    }

    private static func sequence(_ nodes: [Node]) -> Yams.Node {
        .sequence(Yams.Node.Sequence(nodes.map(mapping)))
    }

    private static func mapping(_ node: Node) -> Yams.Node {
        // Keys are always quoted: single characters like `y`, `n` or `~` mean something else unquoted.
        var pairs: [(Yams.Node, Yams.Node)] = [("key", Yams.Node(node.key, Tag(.str), .doubleQuoted))]
        if let label = node.label, !label.isEmpty { pairs.append(("label", scalar(label))) }
        if let icon = node.icon, !icon.isEmpty { pairs.append(("icon", scalar(icon))) }
        switch node.content {
        case .action(let action):
            pairs.append((Yams.Node(action.kind.rawValue), scalar(action.value)))
        case .group(let children):
            pairs.append(("group", sequence(children)))
        }
        return .mapping(Yams.Node.Mapping(pairs))
    }

    /// A string scalar, quoted when YAML would otherwise read it as something else.
    private static func scalar(_ value: String) -> Yams.Node {
        let plainIsSafe = (try? Yams.load(yaml: value) as? String) == value
            && !value.contains(": ") && !value.contains(" #")
        return Yams.Node(value, Tag(.str), plainIsSafe ? .any : .doubleQuoted)
    }
}
