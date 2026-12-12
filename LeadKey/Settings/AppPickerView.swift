import AppKit
import SwiftUI

nonisolated struct AppEntry: Identifiable, Hashable, Sendable {
    let path: String
    let name: String
    var id: String { path }
}

/// Installed apps from the standard application folders, scanned once in the background.
@Observable
final class AppCatalog {
    static let shared = AppCatalog()

    private(set) var apps: [AppEntry] = []
    private(set) var isLoaded = false
    @ObservationIgnored private var loading: Task<Void, Never>?

    func load() {
        guard !isLoaded, loading == nil else { return }
        loading = Task {
            let apps = await Task.detached(priority: .userInitiated) { Self.scan() }.value
            self.apps = apps
            self.isLoaded = true
            self.loading = nil
        }
    }

    nonisolated private static func scan() -> [AppEntry] {
        let fm = FileManager.default
        let roots = [
            "/Applications",
            "/Applications/Utilities",
            "/System/Applications",
            "/System/Applications/Utilities",
            fm.homeDirectoryForCurrentUser.appending(path: "Applications").path,
        ]
        // Apps that live outside the usual folders.
        let extras = ["/System/Library/CoreServices/Finder.app"]
        var seen: Set<String> = []
        var entries: [AppEntry] = []

        func add(_ url: URL) {
            let resolved = url.resolvingSymlinksInPath()
            // Safari and other cryptex apps appear twice: as a symlink and at their real path.
            guard seen.insert(resolved.path).inserted else { return }
            let name = fm.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
            entries.append(AppEntry(path: url.standardizedFileURL.path, name: name))
        }

        for root in roots {
            let rootURL = URL(filePath: root).standardizedFileURL
            guard let items = try? fm.contentsOfDirectory(at: rootURL, includingPropertiesForKeys: nil) else { continue }
            for item in items {
                if item.pathExtension == "app" {
                    add(item)
                } else if (try? item.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true,
                          let nested = try? fm.contentsOfDirectory(at: item, includingPropertiesForKeys: nil) {
                    // One level of folders, e.g. /Applications/Setapp/*.app
                    nested.filter { $0.pathExtension == "app" }.forEach(add)
                }
            }
        }
        extras.filter { fm.fileExists(atPath: $0) }.forEach { add(URL(filePath: $0)) }
        return entries.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

/// Searchable list of installed apps. Arrow keys move, Return or double-click chooses.
struct AppPickerView: View {
    let selectedPath: String?
    let onChoose: (AppEntry) -> Void
    let onCancel: () -> Void

    private let catalog = AppCatalog.shared
    @State private var query = ""
    @State private var selection: String?
    @FocusState private var searchFocused: Bool

    private var matches: [AppEntry] {
        guard !query.isEmpty else { return catalog.apps }
        return catalog.apps.filter { $0.name.localizedStandardContains(query) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Choose App").font(.headline)

            TextField("Search apps", text: $query)
                .textFieldStyle(.roundedBorder)
                .focused($searchFocused)
                .onSubmit(chooseSelection)
                .onKeyPress(.downArrow) { moveSelection(by: 1); return .handled }
                .onKeyPress(.upArrow) { moveSelection(by: -1); return .handled }

            ScrollViewReader { proxy in
                List(matches, selection: $selection) { app in
                    Label {
                        Text(app.name).lineLimit(1)
                    } icon: {
                        Image(nsImage: IconCache.fileIcon(atPath: app.path))
                            .resizable()
                            .frame(width: 20, height: 20)
                    }
                    .tag(app.path)
                    .contentShape(.rect)
                    .onTapGesture(count: 2) { onChoose(app) }
                    .simultaneousGesture(TapGesture().onEnded { selection = app.path })
                }
                .listStyle(.inset)
                .overlay {
                    if !catalog.isLoaded {
                        ProgressView()
                    } else if matches.isEmpty {
                        Text("No apps found").foregroundStyle(.secondary)
                    }
                }
                .onChange(of: selection) { _, path in
                    if let path { proxy.scrollTo(path) }
                }
            }

            HStack {
                Spacer()
                Button("Cancel", action: onCancel)
                    .keyboardShortcut(.cancelAction)
                Button("Choose", action: chooseSelection)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!matches.contains { $0.path == selection })
            }
        }
        .padding(20)
        .frame(width: 420, height: 480)
        .onAppear {
            catalog.load()
            searchFocused = true
            selectDefault()
        }
        .onChange(of: catalog.isLoaded) { selectDefault() }
        .onChange(of: query) { selection = matches.first?.path }
    }

    private func selectDefault() {
        let resolved = selectedPath.map { URL(filePath: $0).standardizedFileURL.path }
        selection = matches.first { $0.path == resolved }?.path ?? matches.first?.path
    }

    private func moveSelection(by offset: Int) {
        let list = matches
        guard !list.isEmpty else { return }
        let current = list.firstIndex { $0.path == selection } ?? 0
        selection = list[min(max(current + offset, 0), list.count - 1)].path
    }

    private func chooseSelection() {
        guard let app = matches.first(where: { $0.path == selection }) else { return }
        onChoose(app)
    }
}
