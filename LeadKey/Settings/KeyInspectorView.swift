import AppKit
import SwiftUI

private struct Field: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value)
                .lineLimit(1)
                .truncationMode(.middle)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.background.opacity(0.6), in: .rect(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.separator))
        }
    }
}

/// Panel for the selected key.
struct KeyDetailPanel: View {
    let node: Node
    /// Saves the edited key. Returns an error message, or `nil` if it worked.
    let onSave: (Node) -> String?
    let onTry: () -> Void
    let onDelete: () -> Void
    let onOpenGroup: () -> Void

    @State private var isEditing = false
    @State private var key = ""
    @State private var label = ""
    @State private var icon = ""
    @State private var value = ""
    @State private var error: String?

    private var kind: NodeKind { NodeKind(node) }

    private var target: String {
        switch node.content {
        case .group(let children): children.count == 1 ? "1 item" : "\(children.count) items"
        case .action(let action):
            switch action.kind {
            case .app, .folder: (action.value as NSString).abbreviatingWithTildeInPath
            case .system: SystemAction.named(action.value)?.title ?? action.value
            default: action.value
            }
        }
    }

    var body: some View {
        Group {
            if isEditing { editForm } else { details }
        }
        .padding(16)
        .frame(width: 360)
    }

    private func startEditing() {
        key = node.key
        label = node.label ?? ""
        icon = node.icon ?? ""
        value = node.action?.value ?? ""
        error = nil
        isEditing = true
    }

    private func save() {
        let content: NodeContent = switch node.content {
        case .group(let children): .group(children)
        case .action(let action): .action(Action(kind: action.kind, value: value))
        }
        let name = label.trimmingCharacters(in: .whitespaces)
        let symbol = icon.trimmingCharacters(in: .whitespaces)
        error = onSave(Node(key: key, label: name.isEmpty ? nil : name, icon: symbol.isEmpty ? nil : symbol, content: content))
    }

    private var canSave: Bool {
        key.count == 1 && (node.isGroup || !value.trimmingCharacters(in: .whitespaces).isEmpty)
    }

    private var editForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Button("Back", systemImage: "chevron.left") { isEditing = false }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                Text("Edit \(kind.title.lowercased()) on key \(node.key.uppercased())").font(.headline)
            }
            TextField("Key", text: $key, prompt: Text("One character"))
                .onChange(of: key) { _, new in if new.count > 1 { key = String(new.suffix(1)) } }
            TextField("Name", text: $label, prompt: Text("Name (optional)"))
            if let action = node.action, action.kind == .system {
                Picker("Action", selection: $value) {
                    ForEach(SystemAction.allCases) { Text($0.title).tag($0.rawValue) }
                }
            } else if node.action?.kind == .shortcut {
                ShortcutPicker(value: $value)
            } else if let action = node.action {
                TextField(
                    action.kind == .url ? "URL" : action.kind == .folder ? "Folder" : action.kind == .app ? "App path" : action.kind == .shortcut ? "Shortcut name" : "Value",
                    text: $value, axis: .vertical
                )
                .lineLimit(1...4)
            }
            TextField("Icon", text: $icon, prompt: Text("SF Symbol name or image path (optional)"))
            if let error {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red).font(.callout).lineLimit(2)
            }
            HStack {
                Spacer()
                Button("Cancel") { isEditing = false }
                Button("Save", action: save)
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
                    .disabled(!canSave)
            }
        }
        .textFieldStyle(.roundedBorder)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                NodeIcon(node: node)
                    .frame(width: 30, height: 30)
                    .frame(width: 46, height: 46)
                    .background(kind.color.opacity(0.18), in: .rect(cornerRadius: 13))
                VStack(alignment: .leading, spacing: 2) {
                    Text(node.displayLabel).font(.headline).lineLimit(1)
                    Text("\(kind.title) on key \(node.key.uppercased())").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                KeyCap(key: node.key.uppercased(), emphasized: true)
            }
            Field(title: "Name", value: node.displayLabel)
            Field(title: node.isGroup ? "Contains" : "Opens", value: target)
            HStack(spacing: 6) {
                ForEach(NodeKind.allCases) { item in
                    Text(item.title)
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(item == kind ? item.color : Color.secondary.opacity(0.15), in: .capsule)
                        .foregroundStyle(item == kind ? Color.white : .secondary)
                }
            }
            HStack {
                if node.isGroup {
                    Button("Open group", action: onOpenGroup)
                } else {
                    Button("Try it now", action: onTry)
                }
                Button("Edit…", action: startEditing)
                Spacer()
                Button("Delete", role: .destructive, action: onDelete)
            }
            .controlSize(.regular)
        }
    }
}

/// What's been typed into the assign popover. Lives outside the popover so it survives the
/// popover closing while the folder chooser is up.
@Observable
final class AddDraft {
    var step: NodeKind?
    var value = ""
    var label = ""

    func reset() { step = nil; value = ""; label = "" }
}

/// Panel for a free key: pick an app straight away, or start a link, folder, system action, shortcut or group.
struct KeyAddPanel: View {
    let key: String
    let onPickApp: (AppEntry) -> Void
    /// Creates the key. Returns an error message, or `nil` if it worked.
    let onCreate: (Node) -> String?
    let draft: AddDraft
    /// App paths that already have a key at this level.
    let assigned: Set<String>
    let onChooseFolder: () -> Void

    private let catalog = AppCatalog.shared
    @State private var query = ""
    private var step: NodeKind? { draft.step }
    @State private var error: String?

    private var suggestions: [AppEntry] {
        let text = query.trimmingCharacters(in: .whitespaces)
        if !text.isEmpty {
            return Array(catalog.apps.filter { $0.name.localizedStandardContains(text) }.prefix(8))
        }
        let running = runningApps.filter { !assigned.contains($0.path) }
        return Array((running.isEmpty ? startingWithKey : running).prefix(running.isEmpty ? 4 : 8))
    }

    /// Installed apps whose name starts with this key, for when nothing suggestable is running.
    private var startingWithKey: [AppEntry] {
        catalog.apps.filter { !assigned.contains($0.path) && $0.name.lowercased().hasPrefix(key.lowercased()) }
    }

    private var runningApps: [AppEntry] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != Bundle.main.bundleIdentifier }
            .compactMap { app in
                guard let url = app.bundleURL, let name = app.localizedName else { return nil }
                return AppEntry(path: url.standardizedFileURL.path, name: name)
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    @FocusState private var searchFocused: Bool

    var body: some View {
        @Bindable var draft = draft
        Group {
            if let step { form(for: step) } else { picker }
        }
        .padding(16)
        .frame(width: 380)
        .onAppear {
            catalog.load()
            searchFocused = true
        }
    }

    private func form(for kind: NodeKind) -> some View {
        @Bindable var draft = draft
        return formContent(for: kind, draft: $draft)
    }

    private func formContent(for kind: NodeKind, draft: Bindable<AddDraft>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Button("Back", systemImage: "chevron.left") { self.draft.reset(); error = nil }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(kind.title) on key \(key.uppercased())").font(.headline)
                    Text(formHint(kind)).font(.caption).foregroundStyle(.secondary)
                }
            }
            TextField("Name", text: draft.label, prompt: Text("Name (optional)"))
            switch kind {
            case .link:
                TextField("URL", text: draft.value, prompt: Text("https://… or any app link"))
                    .focused($searchFocused)
            case .folder:
                HStack {
                    TextField("Folder", text: draft.value, prompt: Text("~/Downloads"))
                        .focused($searchFocused)
                    Button("Choose…", action: onChooseFolder)
                }
            case .shortcut:
                ShortcutPicker(value: draft.value, focus: $searchFocused)
            case .system:
                Picker("Action", selection: draft.value) {
                    ForEach(SystemAction.allCases) { Text($0.title).tag($0.rawValue) }
                }
            default:
                EmptyView()
            }
            if let error {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red).font(.callout).lineLimit(2)
            }
            HStack {
                Spacer()
                Button("Add") { create(kind) }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
                    .disabled(kind != .group && draft.wrappedValue.value.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .textFieldStyle(.roundedBorder)
        .onAppear { searchFocused = true }
    }

    private func formHint(_ kind: NodeKind) -> String {
        switch kind {
        case .link: "Opens in your default browser or app."
        case .folder: "Opens in Finder."
        case .system: "Lock, sleep, dark mode, volume and more."
        case .shortcut: "Runs a shortcut from the Shortcuts app."
        default: "Add items to it after creating."
        }
    }

    private func create(_ kind: NodeKind) {
        let text = draft.value.trimmingCharacters(in: .whitespaces)
        let content: NodeContent = switch kind {
        case .group: .group([])
        case .link: .action(Action(kind: .url, value: text))
        case .folder: .action(Action(kind: .folder, value: text))
        case .system: .action(Action(kind: .system, value: text))
        case .shortcut: .action(Action(kind: .shortcut, value: text))
        case .app: .action(Action(kind: .app, value: text))
        }
        let name = draft.label.trimmingCharacters(in: .whitespaces)
        error = onCreate(Node(key: key, label: name.isEmpty ? nil : name, icon: nil, content: content))
    }

    private var picker: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text(key.uppercased())
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.tint)
                    .frame(width: 40, height: 40)
                    .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(.tint, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Assign key \(key.uppercased())").font(.headline)
                    Text("Pick an app, or choose another kind.").font(.caption).foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.tint)
                TextField("Search apps", text: $query)
                    .textFieldStyle(.plain)
                    .focused($searchFocused)
                    .onSubmit { if let first = suggestions.first { onPickApp(first) } }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.quaternary.opacity(0.6), in: .capsule)
            .overlay(Capsule().strokeBorder(.tint, lineWidth: 1.5))

            Text(query.isEmpty ? "SUGGESTIONS" : "APPS")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(suggestions) { app in
                    Button { onPickApp(app) } label: {
                        HStack(spacing: 8) {
                            if let image = IconCache.appIcon(for: app.path) {
                                Image(nsImage: image).resizable().frame(width: 24, height: 24)
                            }
                            Text(app.name).lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 6)
                        .padding(.horizontal, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 9))
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
            if suggestions.isEmpty {
                Text(catalog.isLoaded ? "No matching apps" : "Loading apps…")
                    .foregroundStyle(.secondary)
            }

            Text("OR CHOOSE")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack(spacing: 7) {
                ForEach([NodeKind.link, .folder, .system, .shortcut, .group]) { kind in
                    Button(kind.title) {
                        if kind == .system { draft.value = SystemAction.allCases[0].rawValue }
                        draft.step = kind
                    }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                        .controlSize(.small)
                }
            }
        }
    }
}
