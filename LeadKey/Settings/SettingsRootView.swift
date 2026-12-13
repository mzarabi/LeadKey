import SwiftUI

enum SettingsTab: Int, CaseIterable, Identifiable {
    case general, behavior, keys, about

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .general: "General"
        case .behavior: "Behavior"
        case .keys: "Keys"
        case .about: "About"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape.fill"
        case .behavior: "slider.horizontal.3"
        case .keys: "keyboard.fill"
        case .about: "info"
        }
    }

    var tint: Color {
        switch self {
        case .general: .gray
        case .behavior: .indigo
        case .keys: .orange
        case .about: .teal
        }
    }

    /// Extra words the sidebar search matches on.
    var keywords: String {
        switch self {
        case .general: "leader key trigger launch login dock menu bar position screen modifier tap hold shortcut permission accessibility input monitoring"
        case .behavior: "apps search cheatsheet history delay hide cycle"
        case .keys: "editor tree groups apps actions config yaml file reload location issues"
        case .about: "version"
        }
    }

    /// Pages sit in groups, separated by a gap in the sidebar.
    static let groups: [[SettingsTab]] = [[.general, .behavior], [.keys], [.about]]
}

@Observable
final class SettingsNavigation {
    var selection: SettingsTab = .general
}

struct SettingsRootView: View {
    let model: AppModel
    let navigation: SettingsNavigation
    @State private var query = ""

    private var matches: [[SettingsTab]] {
        let text = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !text.isEmpty else { return SettingsTab.groups }
        return SettingsTab.groups
            .map { $0.filter { ($0.title + " " + $0.keywords).lowercased().contains(text) } }
            .filter { !$0.isEmpty }
    }

    var body: some View {
        @Bindable var navigation = navigation
        NavigationSplitView {
            VStack(spacing: 0) {
                searchField
                statusRow
                List(selection: $navigation.selection) {
                    ForEach(matches.joined().map { $0 }, id: \.self) { SidebarRow(tab: $0).tag($0) }
                }
                .listStyle(.sidebar)
                .environment(\.defaultMinListRowHeight, 36)
                .scrollContentBackground(.hidden)
            }
            .navigationSplitViewColumnWidth(220)
        } detail: {
            detail
                .navigationTitle(navigation.selection.title)
        }
        .onChange(of: query) { _, _ in
            if let first = matches.first?.first, !matches.joined().contains(navigation.selection) {
                navigation.selection = first
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Search Settings", text: $query)
                .textFieldStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(.quaternary.opacity(0.6), in: .capsule)
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    private var statusRow: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSImage(named: "AppIcon") ?? NSApp.applicationIconImage)
                .resizable()
                .frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text("LeadKey").fontWeight(.medium)
                if model.trigger.needsPermission {
                    Text("Needs permission").font(.caption).foregroundStyle(.orange)
                } else {
                    Text("Running").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private var detail: some View {
        switch navigation.selection {
        case .general: GeneralSettingsView(preferences: model.preferences, trigger: model.trigger)
        case .behavior: BehaviorSettingsView(preferences: model.preferences)
        case .keys: KeysSettingsView(model: model)
        case .about: AboutSettingsView()
        }
    }
}

private struct SidebarRow: View {
    let tab: SettingsTab

    var body: some View {
        Label {
            Text(tab.title)
                .padding(.vertical, 4)
        } icon: {
            Image(systemName: tab.symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(tab.tint.gradient, in: .rect(cornerRadius: 6))
        }
    }
}
