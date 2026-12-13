import Foundation

/// Pure edits on the key tree, addressed by key paths (["o", "m"] is item m inside group o).
/// Every function returns a new tree or throws, so the Settings editor can't leave it half-changed.
nonisolated enum TreeEdit {
    enum Destination: Hashable, Sendable {
        /// Append inside the group at this path (`[]` is the top level).
        case inside([String])
        /// Insert just before the item at this path.
        case before([String])

        var parentPath: [String] {
            switch self {
            case .inside(let path): path
            case .before(let path): Array(path.dropLast())
            }
        }
    }

    enum Failure: LocalizedError, Equatable {
        case invalidKey
        case duplicateKey(String)
        case notFound
        case moveIntoItself

        var errorDescription: String? {
            switch self {
            case .invalidKey: "The key must be a single character."
            case .duplicateKey(let key): "\"\(key)\" is already used at this level."
            case .notFound: "That item no longer exists. The config may have changed on disk."
            case .moveIntoItself: "A group can't be moved into itself."
            }
        }
    }

    static func children(at path: [String], in root: [Node]) -> [Node]? {
        var level = root
        for key in path {
            guard let node = level.first(where: { $0.key == key }), node.isGroup else { return nil }
            level = node.children
        }
        return level
    }

    static func replacingChildren(at path: [String], in root: [Node], with children: [Node]) throws -> [Node] {
        guard let key = path.first else { return children }
        guard let index = root.firstIndex(where: { $0.key == key }), root[index].isGroup else {
            throw Failure.notFound
        }
        var result = root
        let inner = try replacingChildren(at: Array(path.dropFirst()), in: root[index].children, with: children)
        result[index].content = .group(inner)
        return result
    }

    /// Adds `node` to the group at `path`, or replaces the item currently keyed `originalKey` there.
    static func upsert(_ node: Node, replacing originalKey: String?, at path: [String], in root: [Node]) throws -> [Node] {
        guard node.key.count == 1 else { throw Failure.invalidKey }
        guard var siblings = children(at: path, in: root) else { throw Failure.notFound }

        if siblings.contains(where: { $0.key == node.key && $0.key != originalKey }) {
            throw Failure.duplicateKey(node.key)
        }
        if let originalKey {
            guard let index = siblings.firstIndex(where: { $0.key == originalKey }) else { throw Failure.notFound }
            siblings[index] = node
        } else {
            siblings.append(node)
        }
        return try replacingChildren(at: path, in: root, with: siblings)
    }

    static func remove(at path: [String], in root: [Node]) throws -> [Node] {
        guard let key = path.last, var siblings = children(at: Array(path.dropLast()), in: root),
              let index = siblings.firstIndex(where: { $0.key == key })
        else { throw Failure.notFound }
        siblings.remove(at: index)
        return try replacingChildren(at: Array(path.dropLast()), in: root, with: siblings)
    }

    static func move(_ source: [String], to destination: Destination, in root: [Node]) throws -> [Node] {
        guard let key = source.last, let sourceParent = children(at: Array(source.dropLast()), in: root),
              let node = sourceParent.first(where: { $0.key == key })
        else { throw Failure.notFound }

        let parent = destination.parentPath
        if parent.starts(with: source) { throw Failure.moveIntoItself }

        // The last item in a group, moved up to the group's own level, replaces the group on its key.
        if case .inside = destination, source.count >= 2 {
            let groupPath = Array(source.dropLast())
            if groupPath.dropLast() == parent, sourceParent.count == 1, var lifted = sourceParent.first {
                lifted.key = groupPath[groupPath.count - 1]
                return try upsert(lifted, replacing: lifted.key, at: parent, in: root)
            }
        }
        if case .before(let target) = destination, target == source { return root }

        var tree = try remove(at: source, in: root)
        guard var siblings = children(at: parent, in: tree) else { throw Failure.notFound }
        if siblings.contains(where: { $0.key == key }) { throw Failure.duplicateKey(key) }

        switch destination {
        case .inside:
            siblings.append(node)
        case .before(let target):
            guard let index = siblings.firstIndex(where: { $0.key == target.last }) else { throw Failure.notFound }
            siblings.insert(node, at: index)
        }
        tree = try replacingChildren(at: parent, in: tree, with: siblings)
        return tree
    }

    /// Makes a new group at `target`'s key holding the target and the dragged `source`.
    static func group(_ source: [String], onto target: [String], in root: [Node]) throws -> [Node] {
        guard let sourceKey = source.last, let targetKey = target.last,
              let sourceNode = children(at: Array(source.dropLast()), in: root)?.first(where: { $0.key == sourceKey }),
              children(at: Array(target.dropLast()), in: root)?.contains(where: { $0.key == targetKey }) == true
        else { throw Failure.notFound }
        if source == target { return root }
        if target.starts(with: source) { throw Failure.moveIntoItself }
        if sourceKey == targetKey { throw Failure.duplicateKey(sourceKey) }

        let tree = try remove(at: source, in: root)
        let parent = Array(target.dropLast())
        guard let targetNode = children(at: parent, in: tree)?.first(where: { $0.key == targetKey })
        else { throw Failure.notFound }
        let group = Node(key: targetKey, label: nil, icon: nil, content: .group([targetNode, sourceNode]))
        return try upsert(group, replacing: targetKey, at: parent, in: tree)
    }

    /// Moves `source` to the free key `key` in the group at `parent`, keeping its contents.
    static func rekey(_ source: [String], to key: String, at parent: [String], in root: [Node]) throws -> [Node] {
        guard key.count == 1 else { throw Failure.invalidKey }
        guard let sourceKey = source.last,
              var node = children(at: Array(source.dropLast()), in: root)?.first(where: { $0.key == sourceKey })
        else { throw Failure.notFound }
        if parent.starts(with: source) { throw Failure.moveIntoItself }
        if Array(source.dropLast()) == parent, sourceKey == key { return root }

        node.key = key
        let tree = try remove(at: source, in: root)
        return try upsert(node, replacing: nil, at: parent, in: tree)
    }

    /// Paths of every group, for "expand all".
    static func groupPaths(in nodes: [Node], prefix: [String] = []) -> Set<[String]> {
        nodes.reduce(into: []) { paths, node in
            guard node.isGroup else { return }
            let path = prefix + [node.key]
            paths.insert(path)
            paths.formUnion(groupPaths(in: node.children, prefix: path))
        }
    }
}
