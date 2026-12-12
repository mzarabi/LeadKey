import SwiftUI

/// Visual editor for the key tree. Every change is written straight back to config.yaml.
struct KeysSettingsView: View {
    let model: AppModel

    @State private var expanded: Set<[String]> = []
    @State private var didInitialExpand = false
    @State private var editing: NodeEditRequest?
    @State private var saveError: String?

    private var config: ConfigStore { model.config }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let loadError = config.loadError {
                banner(
                    "Fix config.yaml to edit here",
                    detail: loadError,
                    systemImage: "xmark.octagon.fill", tint: .red
                )
            } else if !config.issues.isEmpty {
                banner(
                    "\(config.issues.count) item\(config.issues.count == 1 ? "" : "s") in config.yaml can't be loaded",
                    detail: "They aren't shown here, and saving from here will remove them. See the Config tab.",
                    systemImage: "exclamationmark.triangle.fill", tint: .yellow
                )
            }
            if config.commentsBackedUp {
                backupBanner
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 1) {
                    ForEach(rows, id: \.path) { row in
                        NodeRow(
                            row: row,
                            isExpanded: expanded.contains(row.path),
                            onToggle: { toggle(row.path) },
                            onEdit: { editing = NodeEditRequest(parentPath: row.parentPath, original: row.node) },
                            onAdd: { group in
                                expanded.insert(row.path)
                                editing = NodeEditRequest(parentPath: row.path, original: nil, newGroup: group)
                            },
                            onDelete: { apply { try TreeEdit.remove(at: row.path, in: $0) } },
                            onDrop: { source, destination in move(source, to: destination) }
                        )
                    }
                    if rows.isEmpty {
                        Text("No keys yet. Add your first one below.")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 40)
                    }
                    RootDropZone { source in move(source, to: .inside([])) }
                }
                .padding(8)
            }
            .background(.background.secondary, in: .rect(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.separator))
            .disabled(config.loadError != nil)

            HStack {
                Menu {
                    Button("Add Item…") { editing = NodeEditRequest(parentPath: [], original: nil) }
                    Button("Add Group…") { editing = NodeEditRequest(parentPath: [], original: nil, newGroup: true) }
                } label: {
                    Label("Add", systemImage: "plus")
                }
                .fixedSize()
                .disabled(config.loadError != nil)

                if let saveError {
                    Label(saveError, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .font(.callout)
                        .lineLimit(1)
                }
                Spacer()
                Text("Drag to reorder or move into a group.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 12)
        }
        .padding(20)
        .sheet(item: $editing) { request in
            NodeEditorView(request: request) { node in
                save(node, for: request)
            } onCancel: {
                editing = nil
            }
        }
        .onAppear {
            guard !didInitialExpand else { return }
            didInitialExpand = true
            expanded = TreeEdit.groupPaths(in: config.nodes)
        }
        .onChange(of: config.nodes) { old, new in
            // Expand newly added groups, forget removed ones.
            let groups = TreeEdit.groupPaths(in: new)
            expanded = expanded.intersection(groups).union(groups.subtracting(TreeEdit.groupPaths(in: old)))
        }
    }

    // MARK: Rows

    struct Row {
        let node: Node
        let path: [String]
        var parentPath: [String] { Array(path.dropLast()) }
        var depth: Int { path.count - 1 }
    }

    private var rows: [Row] {
        func flatten(_ nodes: [Node], prefix: [String]) -> [Row] {
            nodes.flatMap { node -> [Row] in
                let path = prefix + [node.key]
                let row = Row(node: node, path: path)
                guard node.isGroup, expanded.contains(path) else { return [row] }
                return [row] + flatten(node.children, prefix: path)
            }
        }
        return flatten(config.nodes, prefix: [])
    }

    private func toggle(_ path: [String]) {
        if expanded.contains(path) { expanded.remove(path) } else { expanded.insert(path) }
    }

    // MARK: Changes

    private func save(_ node: Node, for request: NodeEditRequest) -> String? {
        let error = apply {
            try TreeEdit.upsert(node, replacing: request.original?.key, at: request.parentPath, in: $0)
        }
        if error == nil { editing = nil }
        return error
    }

    private func move(_ source: [String], to destination: TreeEdit.Destination) {
        if apply({ try TreeEdit.move(source, to: destination, in: $0) }) == nil,
           case .inside(let path) = destination, !path.isEmpty {
            expanded.insert(path)
        }
    }

    /// Applies an edit and writes the file. Returns an error message on failure.
    @discardableResult
    private func apply(_ edit: ([Node]) throws -> [Node]) -> String? {
        do {
            try config.save(edit(config.nodes))
            saveError = nil
            return nil
        } catch {
            let message = error.localizedDescription
            saveError = message
            return message
        }
    }

    private func banner(_ title: String, detail: String, systemImage: String, tint: Color) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).fontWeight(.medium)
                Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(3)
            }
        } icon: {
            Image(systemName: systemImage).foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(tint.opacity(0.1), in: .rect(cornerRadius: 8))
        .padding(.bottom, 10)
    }

    private var backupBanner: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "doc.badge.clock").foregroundStyle(.blue)
            VStack(alignment: .leading, spacing: 2) {
                Text("Comments in \(config.url.lastPathComponent) were removed").fontWeight(.medium)
                Text("Saving from here can't keep them. The previous version is saved as \(config.backupURL.lastPathComponent).")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(3)
            }
            Spacer(minLength: 8)
            Button("Reveal") { config.revealBackupInFinder() }
                .controlSize(.small)
            Button("Dismiss", systemImage: "xmark") { config.commentsBackedUp = false }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
        }
        .padding(10)
        .background(Color.blue.opacity(0.1), in: .rect(cornerRadius: 8))
        .padding(.bottom, 10)
    }
}

// MARK: - Row view

/// Drag payload: the item's key path, joined with a separator that can't be a key.
private enum DragPath {
    static let separator: Character = "\u{1F}"
    static let prefix = "leadkey-node:"

    static func encode(_ path: [String]) -> String {
        prefix + path.joined(separator: String(separator))
    }

    static func decode(_ string: String) -> [String]? {
        guard string.hasPrefix(prefix) else { return nil }
        return string.dropFirst(prefix.count).split(separator: separator, omittingEmptySubsequences: false).map(String.init)
    }
}

private struct NodeRow: View {
    let row: KeysSettingsView.Row
    let isExpanded: Bool
    let onToggle: () -> Void
    let onEdit: () -> Void
    let onAdd: (_ group: Bool) -> Void
    let onDelete: () -> Void
    let onDrop: (_ source: [String], _ destination: TreeEdit.Destination) -> Void

    @State private var hovered = false
    @State private var dropTarget = false

    private var node: Node { row.node }

    var body: some View {
        HStack(spacing: 8) {
            disclosure
            KeyCap(key: node.key, emphasized: node.isGroup)
            NodeIcon(node: node)
                .frame(width: 20, height: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(node.displayLabel).lineLimit(1)
                if let detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Spacer(minLength: 8)

            if node.isGroup {
                Menu {
                    Button("Add Item…") { onAdd(false) }
                    Button("Add Group…") { onAdd(true) }
                } label: {
                    Image(systemName: "plus")
                }
                .menuStyle(.button)
                .buttonStyle(.borderless)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("Add inside \(node.displayLabel)")
            }
            Menu {
                Button("Edit…", action: onEdit)
                Divider()
                Button("Delete", role: .destructive, action: onDelete)
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.button)
            .buttonStyle(.borderless)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("More")
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 6)
        .padding(.leading, CGFloat(row.depth) * 22)
        .background(background, in: .rect(cornerRadius: 6))
        .overlay(alignment: .top) {
            if dropTarget, !node.isGroup {
                Rectangle().fill(.tint).frame(height: 2).padding(.leading, CGFloat(row.depth) * 22)
            }
        }
        .contentShape(.rect)
        .onHover { hovered = $0 }
        .onTapGesture(count: 2, perform: onEdit)
        .contextMenu {
            Button("Edit…", action: onEdit)
            if node.isGroup {
                Button("Add Item…") { onAdd(false) }
                Button("Add Group…") { onAdd(true) }
            }
            Divider()
            Button("Delete", role: .destructive, action: onDelete)
        }
        .draggable(DragPath.encode(row.path))
        .dropDestination(for: String.self) { items, _ in
            guard let source = items.first.flatMap(DragPath.decode), source != row.path else { return false }
            // Dropping on a group puts it inside; on an item, just before it.
            onDrop(source, node.isGroup ? .inside(row.path) : .before(row.path))
            return true
        } isTargeted: { dropTarget = $0 }
    }

    private var background: some ShapeStyle {
        if dropTarget && node.isGroup { return AnyShapeStyle(.tint.opacity(0.2)) }
        return hovered ? AnyShapeStyle(.quaternary) : AnyShapeStyle(Color.clear)
    }

    @ViewBuilder
    private var disclosure: some View {
        if node.isGroup {
            Button(action: onToggle) {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .frame(width: 14, height: 22)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
        } else {
            Color.clear.frame(width: 14, height: 22)
        }
    }

    private var detail: String? {
        switch node.content {
        case .group(let children):
            return children.count == 1 ? "1 item" : "\(children.count) items"
        case .action(let action):
            let value = action.kind == .app || action.kind == .folder
                ? (action.value as NSString).abbreviatingWithTildeInPath : action.value
            // Skip the detail when it would just repeat the name.
            return value == node.displayLabel ? nil : value
        }
    }
}

/// Bottom drop area for moving an item back to the top level.
private struct RootDropZone: View {
    let onDrop: ([String]) -> Void
    @State private var targeted = false

    var body: some View {
        Text("Drop here to move to the end of the top level")
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 28)
            .background(targeted ? AnyShapeStyle(.tint.opacity(0.15)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 6))
            .opacity(targeted ? 1 : 0.6)
            .dropDestination(for: String.self) { items, _ in
                guard let source = items.first.flatMap(DragPath.decode), !source.isEmpty else { return false }
                onDrop(source)
                return true
            } isTargeted: { targeted = $0 }
    }
}
