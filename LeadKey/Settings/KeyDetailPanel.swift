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
            ErrorLabel(message: error)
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
