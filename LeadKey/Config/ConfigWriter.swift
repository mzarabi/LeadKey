import Foundation
import Yams

/// Serializes the key tree back to YAML in the same shape `ConfigParser` reads.
/// Field order is stable (`key`, `label`, `icon`, then the action or `group`) so diffs stay small.
nonisolated enum ConfigWriter {
    static let header = """
        # LeadKey config. Edited from LeadKey Settings › Keys, but hand edits work too
        # and reload automatically. Each item has a one-character `key` and exactly one of
        # `app`, `url`, `folder`, `system`, `shortcut` or `group`; `label` and `icon` are optional.
        # Saving from Settings rewrites this file without comments. If it had any, the
        # previous version is kept next to it as a .bak file.

        """

    /// The header written before backups existed, so those files aren't seen as commented.
    private static let legacyHeader = """
        # LeadKey config. Edited from LeadKey Settings › Keys, but hand edits work too
        # and reload automatically. Each item has a one-character `key` and exactly one of
        # `app`, `url`, `command`, `folder` or `group`; `label` and `icon` are optional.

        """

    /// Whether `text` has comments that a rewrite would drop. The header this writer adds
    /// doesn't count. Errs towards `true` (a `#` inside a block scalar counts), since the cost
    /// of a false positive is only an extra backup.
    static func hasUserComments(_ text: String) -> Bool {
        let known = [header, legacyHeader].first { text.hasPrefix($0) }
        let body = known.map { String(text.dropFirst($0.count)) } ?? text
        return body.split(whereSeparator: \.isNewline).contains(where: lineHasComment)
    }

    /// A `#` starts a comment at the start of a line or after whitespace, outside quotes.
    private static func lineHasComment(_ line: Substring) -> Bool {
        var quote: Character?
        var previous: Character = " "
        var escaped = false
        for char in line {
            if let open = quote {
                if open == "\"", char == "\\", !escaped {
                    escaped = true
                    previous = char
                    continue
                }
                // `''` inside single quotes closes and reopens, which works out the same.
                if char == open, !escaped { quote = nil }
                escaped = false
            } else if char == "#", previous.isWhitespace {
                return true
            } else if (char == "\"" || char == "'"), previous.isWhitespace || ":-[{,".contains(previous) {
                quote = char
            }
            previous = char
        }
        return false
    }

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
