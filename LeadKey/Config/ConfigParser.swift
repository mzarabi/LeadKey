import Foundation
import Yams

/// Parses and validates the YAML key tree.
///
/// Expected shape: a list of nodes. Each node has a `key`, an optional `label` and `icon`,
/// and exactly one of `app`, `url`, `folder`, `system`, `shortcut` or `group`.
nonisolated enum ConfigParser {
    struct Result: Sendable {
        var nodes: [Node]
        var issues: [ConfigIssue]
    }

    enum ParseError: LocalizedError {
        case invalidYAML(String)
        case rootNotList
        case tooLarge

        var errorDescription: String? {
            switch self {
            case .invalidYAML(let message): "Invalid YAML: \(message)"
            case .rootNotList: "The config must be a list of items at the top level."
            case .tooLarge: "The config is too large (over \(ConfigParser.maxBytes / 1024) KB)."
            }
        }
    }

    private struct RawNode: Decodable {
        var key: String?
        var label: String?
        var icon: String?
        var app: String?
        var url: String?
        var folder: String?
        var system: String?
        var shortcut: String?
        var group: [RawNode]?
    }

    /// Limits that keep a pasted-in or generated config from exhausting memory or the stack.
    static let maxBytes = 1_000_000
    static let maxDepth = 16

    static func parse(_ yaml: String) throws -> Result {
        guard yaml.utf8.count <= maxBytes else { throw ParseError.tooLarge }
        if yaml.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return Result(nodes: [], issues: [])
        }
        let raw: [RawNode]
        do {
            // A file with only comments has no document, which we treat as empty.
            guard let document = try Yams.compose(yaml: yaml), document.null == nil else {
                return Result(nodes: [], issues: [])
            }
            raw = try YAMLDecoder().decode([RawNode].self, from: document)
        } catch DecodingError.typeMismatch(_, let context) where context.codingPath.isEmpty {
            throw ParseError.rootNotList
        } catch let error as DecodingError {
            throw ParseError.invalidYAML(describe(error))
        } catch {
            throw ParseError.invalidYAML(String(describing: error))
        }
        var issues: [ConfigIssue] = []
        let nodes = convert(raw, path: [], issues: &issues)
        return Result(nodes: nodes, issues: issues)
    }

    private static func convert(_ raw: [RawNode], path: [String], issues: inout [ConfigIssue]) -> [Node] {
        var seen: Set<String> = []
        var result: [Node] = []
        guard path.count < maxDepth else {
            issues.append(ConfigIssue(path: path, message: "Groups are nested more than \(maxDepth) levels deep. The rest is ignored."))
            return result
        }

        for (index, item) in raw.enumerated() {
            let key = item.key ?? ""
            let here = path + [key.isEmpty ? "#\(index + 1)" : key]

            guard key.count == 1 else {
                let message = key.isEmpty
                    ? "Missing `key`."
                    : "`key` must be a single character, got \"\(key)\"."
                issues.append(ConfigIssue(path: here, message: message))
                continue
            }

            let actions: [(ActionKind, String)] = [
                item.app.map { (.app, $0) },
                item.url.map { (.url, $0) },
                item.folder.map { (.folder, $0) },
                item.system.map { (.system, $0) },
                item.shortcut.map { (.shortcut, $0) },
            ].compactMap { $0 }
            let typeCount = actions.count + (item.group == nil ? 0 : 1)

            guard typeCount == 1 else {
                let message = typeCount == 0
                    ? "Needs one of `app`, `url`, `folder`, `system`, `shortcut` or `group`."
                    : "Has more than one of `app`, `url`, `folder`, `system`, `shortcut` and `group`."
                issues.append(ConfigIssue(path: here, message: message))
                continue
            }

            guard seen.insert(key).inserted else {
                issues.append(ConfigIssue(path: here, message: "Duplicate key \"\(key)\". Only the first one is used."))
                continue
            }

            let content: NodeContent
            if let group = item.group {
                content = .group(convert(group, path: here, issues: &issues))
            } else {
                let (kind, value) = actions[0]
                if value.trimmingCharacters(in: .whitespaces).isEmpty {
                    issues.append(ConfigIssue(path: here, message: "`\(kind.rawValue)` is empty."))
                    continue
                }
                if kind == .system, SystemAction.named(value) == nil {
                    issues.append(ConfigIssue(path: here, message: "Unknown system action \"\(value)\". Use one of: \(SystemAction.idList)."))
                    continue
                }
                content = .action(Action(kind: kind, value: value))
            }
            result.append(Node(key: key, label: item.label, icon: item.icon, content: content))
        }
        return result
    }

    private static func describe(_ error: DecodingError) -> String {
        func path(_ context: DecodingError.Context) -> String {
            let parts = context.codingPath.map { $0.intValue.map { "#\($0 + 1)" } ?? $0.stringValue }
            return parts.isEmpty ? "" : " at \(parts.joined(separator: " › "))"
        }
        switch error {
        case .typeMismatch(_, let context), .valueNotFound(_, let context),
             .keyNotFound(_, let context), .dataCorrupted(let context):
            return context.debugDescription + path(context)
        @unknown default:
            return String(describing: error)
        }
    }
}
