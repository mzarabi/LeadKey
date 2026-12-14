import SwiftUI

/// The user's macOS Shortcuts, read with `shortcuts list`. Reloaded whenever a picker opens,
/// since shortcuts are added and renamed often.
@Observable
final class ShortcutCatalog {
    static let shared = ShortcutCatalog()

    private(set) var names: [String] = []
    private(set) var isLoaded = false
    @ObservationIgnored private var loading: Task<Void, Never>?

    func load() {
        guard loading == nil else { return }
        loading = Task {
            let names = await Task.detached(priority: .userInitiated) { Self.fetch() }.value
            self.names = names
            self.isLoaded = true
            self.loading = nil
        }
    }

    nonisolated static func parse(_ output: String) -> [String] {
        let names = output
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return Array(Set(names)).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    nonisolated private static func fetch() -> [String] {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/shortcuts")
        process.arguments = ["list"]
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let stdout = Pipe()
        process.standardOutput = stdout
        do { try process.run() } catch { return [] }
        ToolRunner.terminate(process, after: 10)
        let data = stdout.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return [] }
        return parse(String(decoding: data, as: UTF8.self))
    }
}

/// A text field for a shortcut's name with the user's shortcuts listed below it. Typing filters
/// the list, clicking a row fills in the exact name, and a name that isn't listed still works.
struct ShortcutPicker: View {
    @Binding var value: String
    var focus: FocusState<Bool>.Binding?

    private let catalog = ShortcutCatalog.shared

    private var matches: [String] {
        let text = value.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return catalog.names }
        return catalog.names.filter { $0.localizedStandardContains(text) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            field
            if !catalog.isLoaded {
                Text("Loading shortcuts…").font(.caption).foregroundStyle(.secondary)
            } else if catalog.names.isEmpty {
                Text("No shortcuts found. You can still type a name.").font(.caption).foregroundStyle(.secondary)
            } else if matches.isEmpty {
                Text("No matching shortcut. The name will be used as typed.").font(.caption).foregroundStyle(.secondary)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(matches, id: \.self) { name in
                            Button { value = name } label: {
                                HStack {
                                    Image(systemName: "wand.and.stars").foregroundStyle(.indigo)
                                    Text(name).lineLimit(1)
                                    Spacer(minLength: 0)
                                    if name == value { Image(systemName: "checkmark").foregroundStyle(.tint) }
                                }
                                .padding(.vertical, 4)
                                .padding(.horizontal, 8)
                                .background(name == value ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 6))
                                .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                // A ScrollView has no ideal height of its own, so a popover would squash it.
                .frame(height: min(CGFloat(matches.count) * 30, 140))
            }
        }
        .onAppear { catalog.load() }
    }

    @ViewBuilder private var field: some View {
        let field = TextField("Shortcut", text: $value, prompt: Text("Search or type a shortcut name"))
        if let focus { field.focused(focus) } else { field }
    }
}
