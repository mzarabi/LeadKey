import AppKit
import SwiftUI

/// What the Keys tab asks the editor to do.
struct NodeEditRequest: Identifiable {
    let id = UUID()
    /// Path of the group the item lives in (`[]` = top level).
    let parentPath: [String]
    /// The item being edited, or `nil` when adding.
    let original: Node?
    /// When adding: start as a group instead of an action.
    var newGroup = false
}

/// Sheet for adding or editing one item.
struct NodeEditorView: View {
    enum Kind: String, CaseIterable, Identifiable {
        case app, url, folder, command, group
        var id: String { rawValue }

        var title: String {
            switch self {
            case .app: "Open App"
            case .url: "Open URL"
            case .folder: "Open Folder"
            case .command: "Run Command"
            case .group: "Group"
            }
        }
    }

    let request: NodeEditRequest
    /// Returns an error message, or `nil` if the save worked.
    let onSave: (Node) -> String?
    let onCancel: () -> Void

    @State private var key: String
    @State private var kind: Kind
    @State private var value: String
    @State private var label: String
    @State private var icon: String
    @State private var error: String?
    @State private var choosingApp = false

    init(request: NodeEditRequest, onSave: @escaping (Node) -> String?, onCancel: @escaping () -> Void) {
        self.request = request
        self.onSave = onSave
        self.onCancel = onCancel
        let node = request.original
        _key = State(initialValue: node?.key ?? "")
        _label = State(initialValue: node?.label ?? "")
        _icon = State(initialValue: node?.icon ?? "")
        switch node?.content {
        case .group: _kind = State(initialValue: .group); _value = State(initialValue: "")
        case .action(let action):
            _kind = State(initialValue: Kind(rawValue: action.kind.rawValue) ?? .app)
            _value = State(initialValue: action.value)
        case nil:
            _kind = State(initialValue: request.newGroup ? .group : .app)
            _value = State(initialValue: "")
        }
    }

    private var isEditingGroup: Bool { request.original?.isGroup == true }

    /// Groups stay groups, actions stay actions, so editing never silently drops a group's contents.
    private var availableKinds: [Kind] {
        if isEditingGroup || (request.original == nil && request.newGroup) { return [.group] }
        return [.app, .url, .folder, .command]
    }

    private var draft: Node {
        let content: NodeContent = switch kind {
        case .group: .group(request.original?.children ?? [])
        case .app: .action(Action(kind: .app, value: value))
        case .url: .action(Action(kind: .url, value: value.trimmingCharacters(in: .whitespaces)))
        case .folder: .action(Action(kind: .folder, value: value))
        case .command: .action(Action(kind: .command, value: value))
        }
        let trimmedLabel = label.trimmingCharacters(in: .whitespaces)
        let trimmedIcon = icon.trimmingCharacters(in: .whitespaces)
        return Node(
            key: key,
            label: trimmedLabel.isEmpty ? nil : trimmedLabel,
            icon: trimmedIcon.isEmpty ? nil : trimmedIcon,
            content: content
        )
    }

    private var canSave: Bool {
        key.count == 1 && (kind == .group || !value.trimmingCharacters(in: .whitespaces).isEmpty)
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    TextField("Key", text: $key, prompt: Text("One character"))
                        .onChange(of: key) { _, new in
                            // Keep only the last typed character.
                            if new.count > 1 { key = String(new.suffix(1)) }
                        }
                    if availableKinds.count > 1 {
                        Picker("Action", selection: $kind) {
                            ForEach(availableKinds) { Text($0.title).tag($0) }
                        }
                        .onChange(of: kind) { value = "" }
                    }
                }

                Section {
                    switch kind {
                    case .app: appRow
                    case .url:
                        TextField("URL", text: $value, prompt: Text("https://… or any app link"))
                    case .folder: folderRow
                    case .command:
                        TextField("Command", text: $value, prompt: Text("Runs in your login shell"), axis: .vertical)
                            .lineLimit(2...5)
                            .font(.body.monospaced())
                    case .group:
                        if let children = request.original?.children {
                            LabeledContent("Contains", value: children.count == 1 ? "1 item" : "\(children.count) items")
                        } else {
                            Text("Add items to the group after saving it.")
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section {
                    TextField("Name", text: $label, prompt: Text(defaultLabel))
                    TextField("Icon", text: $icon, prompt: Text("SF Symbol name or image path"))
                } footer: {
                    Text("Both are optional.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)

            HStack {
                if let error {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .font(.callout)
                        .lineLimit(2)
                }
                Spacer()
                Button("Cancel", action: onCancel)
                    .keyboardShortcut(.cancelAction)
                Button(request.original == nil ? "Add" : "Save") {
                    error = onSave(draft)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!canSave)
            }
            .padding([.horizontal, .bottom], 20)
        }
        .frame(width: 460, height: 400)
        .sheet(isPresented: $choosingApp) {
            AppPickerView(selectedPath: value.isEmpty ? nil : value) { app in
                value = app.path
                choosingApp = false
            } onCancel: {
                choosingApp = false
            }
        }
        .onAppear {
            if kind == .app, value.isEmpty, request.original == nil { choosingApp = true }
        }
    }

    private var defaultLabel: String {
        if kind == .group { return "Group" }
        guard !value.isEmpty else { return "Name" }
        return draft.displayLabel
    }

    private var appRow: some View {
        LabeledContent {
            Button(value.isEmpty ? "Choose App…" : "Change…") { choosingApp = true }
        } label: {
            if value.isEmpty {
                Text("App").foregroundStyle(.secondary)
            } else {
                Label {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(Node(key: "", content: .action(Action(kind: .app, value: value))).displayLabel)
                        Text(value).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    }
                } icon: {
                    if let image = IconCache.appIcon(for: value) {
                        Image(nsImage: image).resizable().frame(width: 28, height: 28)
                    }
                }
            }
        }
    }

    private var folderRow: some View {
        HStack {
            TextField("Folder", text: $value, prompt: Text("~/Downloads"))
            Button("Choose…") {
                let panel = NSOpenPanel()
                panel.canChooseDirectories = true
                panel.canChooseFiles = false
                panel.prompt = "Choose"
                if panel.runModal() == .OK, let url = panel.url {
                    value = (url.path as NSString).abbreviatingWithTildeInPath
                }
            }
        }
    }
}
