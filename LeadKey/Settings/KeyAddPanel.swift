import AppKit
import SwiftUI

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
            ErrorLabel(message: error)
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
