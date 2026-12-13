import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Visual editor for the key tree: a keyboard map of the current level, a list, and a side
/// panel to edit or add. Every change is written straight back to config.yaml.
struct KeysSettingsView: View {
    let model: AppModel

    @State private var levelPath: [String] = []
    @State private var selected: String?
    @State private var adding: String?
    @State private var query = ""
    @State private var saveError: String?
    @State private var draft = AddDraft()
    @State private var preservingDraft = false

    private var config: ConfigStore { model.config }
    private var level: [Node] { TreeEdit.children(at: levelPath, in: config.nodes) ?? [] }
    private var selectedNode: Node? { selected.flatMap { key in level.first { $0.key == key } } }

    /// Keys at this level that aren't on the keyboard map (space, `~`, F-keys, other characters).
    private var otherKeys: [Node] {
        level.filter { !KeyboardMapView.allKeys.contains($0.key) }
    }

    /// Whether a key matches the search box. With no search, everything does.
    private func matches(_ node: Node) -> Bool {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return true }
        return node.key.localizedStandardContains(text) || node.displayLabel.localizedStandardContains(text)
            || (node.action?.value.localizedStandardContains(text) ?? false)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                banners
                header
                levelBar
                mapCard
                Text("Click a key to edit or assign it. Double-click a group to look inside. Drag a key onto another to group it, or onto a pill above to move it there.")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .onChange(of: config.nodes) {
            if TreeEdit.children(at: levelPath, in: config.nodes) == nil { levelPath = [] }
            if selectedNode == nil { selected = nil }
        }
    }

    private var mapCard: some View {
        VStack(spacing: 12) {
                    KeyboardMapView(
                        nodes: level, levelPath: levelPath, selected: selected, adding: adding,
                        matches: matches,
                        onDelete: delete,
                        onDrop: dropOnMap,
                        onPick: { key, node in
                            if key != adding { draft.reset() }
                            selected = node == nil ? nil : key
                            adding = node == nil ? key : nil
                        },
                        onEnter: enter,
                        popoverContent: { AnyView(keyPopover(for: $0, node: $1)) },
                        onDismissPopover: {
                            // The folder chooser takes focus, which closes the popover. Keep the draft.
                            print("[dbg] dismiss preserving=\(preservingDraft) value=\(draft.value)")
                            guard !preservingDraft else { return }
                            selected = nil
                            adding = nil
                            draft.reset()
                        }
                    )
                    if !otherKeys.isEmpty {
                        OtherKeysStrip(
                            nodes: otherKeys, levelPath: levelPath, selected: selected, matches: matches,
                            onPick: { selected = $0.key; adding = nil },
                            onDrop: dropOnMap
                        )
                    }
                    KindLegend()
        }
        .padding(20)
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 18))
        .disabled(config.loadError != nil)
    }

    // MARK: Sections

    @ViewBuilder
    private var banners: some View {
        if let loadError = config.loadError {
            banner(
                "Fix config.yaml to edit here",
                detail: loadError,
                systemImage: "xmark.octagon.fill", tint: .red
            )
        } else if !config.issues.isEmpty {
            banner(
                "\(config.issues.count) item\(config.issues.count == 1 ? "" : "s") in config.yaml can't be loaded",
                detail: "They aren't shown here, and saving from here will remove them.\n"
                    + config.issues.prefix(3).map { "\($0.pathDescription): \($0.message)" }.joined(separator: "\n"),
                systemImage: "exclamationmark.triangle.fill", tint: .yellow
            )
        }
        if config.commentsBackedUp { backupBanner }
    }

    private var header: some View {
        HStack(spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Find a key", text: $query)
                    .textFieldStyle(.plain)
                    .onSubmit {
                        if let first = level.first(where: matches), !query.isEmpty {
                            selected = first.key
                            adding = nil
                        }
                    }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .frame(width: 190)
            .background(.quaternary.opacity(0.6), in: .capsule)

            Spacer()

            Button("Reload", systemImage: "arrow.clockwise") { model.reload() }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .help("Read config.yaml again")

            Menu {
                Button("Open in Editor") { config.openInEditor() }
                Button("Reveal in Finder") { config.revealInFinder() }
                Divider()
                Button("Choose File…", action: chooseFile)
                Button("Use Default Location") { model.setConfigPath(Preferences.defaultConfigPath) }
                    .disabled(model.preferences.configPath == Preferences.defaultConfigPath)
            } label: {
                Label("Config file", systemImage: "doc.text")
            }
            .menuStyle(.button)
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .fixedSize()
            .help((config.url.path as NSString).abbreviatingWithTildeInPath)
        }
    }

    private func chooseFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "yaml"), UTType(filenameExtension: "yml")].compactMap { $0 }
        panel.directoryURL = config.url.deletingLastPathComponent()
        panel.prompt = "Use This File"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        model.setConfigPath((url.path as NSString).abbreviatingWithTildeInPath)
    }

    private var levelBar: some View {
        HStack(spacing: 8) {
            levelPill("Top level", depth: 0)
            ForEach(Array(levelPath.enumerated()), id: \.offset) { index, _ in
                Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.tertiary)
                levelPill(title(forDepth: index + 1), depth: index + 1)
            }
            Spacer()
            if let saveError {
                Label(saveError, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red).lineLimit(1)
            }
        }
        .font(.callout)
    }

    private func levelPill(_ title: String, depth: Int) -> some View {
        LevelPill(
            title: title, isCurrent: depth == levelPath.count,
            onSelect: {
                levelPath = Array(levelPath.prefix(depth))
                selected = nil
                adding = nil
            },
            onDrop: { source in move(source, to: .inside(Array(levelPath.prefix(depth)))) }
        )
    }

    private func title(forDepth depth: Int) -> String {
        var nodes = config.nodes
        var name = ""
        for key in levelPath.prefix(depth) {
            guard let node = nodes.first(where: { $0.key == key }) else { break }
            name = node.displayLabel
            nodes = node.children
        }
        return name
    }

    @ViewBuilder
    private func keyPopover(for key: String, node: Node?) -> some View {
        if let node {
            KeyDetailPanel(
                node: node,
                onSave: { update($0, replacing: node) },
                onTry: { if let action = node.action { ActionRunner.run(action) } },
                onDelete: { delete(node) },
                onOpenGroup: { enter(node) }
            )
        } else {
            KeyAddPanel(
                key: key,
                onPickApp: { addApp($0, key: key) },
                onCreate: { create($0) },
                draft: draft,
                assigned: Set(level.compactMap { $0.action?.kind == .app ? $0.action?.value : nil }),
                onChooseFolder: { chooseFolder(for: key) }
            )
        }
    }

    // MARK: Changes

    private func enter(_ node: Node) {
        guard node.isGroup else { return }
        levelPath.append(node.key)
        selected = nil
        adding = nil
    }

    private func addApp(_ app: AppEntry, key: String) {
        let node = Node(key: key, label: nil, icon: nil, content: .action(Action(kind: .app, value: app.path)))
        if apply({ try TreeEdit.upsert(node, replacing: nil, at: levelPath, in: $0) }) == nil {
            selected = key
            adding = nil
        }
    }

    private func chooseFolder(for key: String) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = "Choose"
        preservingDraft = true
        let chosen = panel.runModal() == .OK ? panel.url : nil
        if let chosen { draft.value = (chosen.path as NSString).abbreviatingWithTildeInPath }
        print("[dbg] chosen value=\(draft.value)")
        // The popover closed behind the panel. Open it again with what was typed. The dismissal
        // callback can arrive after this returns, so keep the guard up until it has settled.
        adding = nil
        DispatchQueue.main.async {
            adding = key
            selected = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { preservingDraft = false }
        }
    }

    private func update(_ node: Node, replacing original: Node) -> String? {
        let error = apply { try TreeEdit.upsert(node, replacing: original.key, at: levelPath, in: $0) }
        if error == nil { selected = node.key }
        return error
    }

    private func create(_ node: Node) -> String? {
        let error = apply { try TreeEdit.upsert(node, replacing: nil, at: levelPath, in: $0) }
        if error == nil {
            selected = node.key
            adding = nil
            draft.reset()
        }
        return error
    }

    private func delete(_ node: Node) {
        if apply({ try TreeEdit.remove(at: levelPath + [node.key], in: $0) }) == nil, selected == node.key {
            selected = nil
        }
    }

    /// A key dragged onto the map: onto an item makes a group, onto a group moves inside, onto a free key moves there.
    private func dropOnMap(_ source: [String], onto key: String) {
        let target = levelPath + [key]
        let targetNode = level.first { $0.key == key }
        let error: String?
        let resultKey: String
        switch targetNode {
        case nil:
            error = apply { try TreeEdit.rekey(source, to: key, at: levelPath, in: $0) }
            resultKey = key
        case let node? where node.isGroup:
            error = apply { try TreeEdit.move(source, to: .inside(target), in: $0) }
            resultKey = key
        default:
            error = apply { try TreeEdit.group(source, onto: target, in: $0) }
            resultKey = key
        }
        if error == nil {
            selected = resultKey
            adding = nil
        }
    }

    private func move(_ source: [String], to destination: TreeEdit.Destination) {
        if apply({ try TreeEdit.move(source, to: destination, in: $0) }) == nil, selected == source.last {
            selected = nil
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


/// Drag payload: the item's key path, joined with a separator that can't be a key.
enum DragPath {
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

// MARK: - Level pill

/// A breadcrumb pill that is also a drop target, so a key can be dragged up to that level.
private struct LevelPill: View {
    let title: String
    let isCurrent: Bool
    let onSelect: () -> Void
    let onDrop: ([String]) -> Void
    @State private var targeted = false

    var body: some View {
        Button(title, action: onSelect)
            .buttonStyle(.plain)
            .fontWeight(isCurrent ? .semibold : .regular)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(
                targeted ? AnyShapeStyle(.tint.opacity(0.5))
                    : isCurrent ? AnyShapeStyle(.tint.opacity(0.25)) : AnyShapeStyle(.quaternary.opacity(0.7)),
                in: .capsule
            )
            .dropDestination(for: String.self) { items, _ in
                guard let source = items.first.flatMap(DragPath.decode), !source.isEmpty else { return false }
                onDrop(source)
                return true
            } isTargeted: { targeted = $0 }
    }
}
