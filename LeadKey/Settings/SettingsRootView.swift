import SwiftUI

enum SettingsTab: Int, CaseIterable, Identifiable {
    case general, appearance, behavior, search, keys, about

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .general: "General"
        case .appearance: "Appearance"
        case .behavior: "Behavior"
        case .search: "Search"
        case .keys: "Keys"
        case .about: "About"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape.fill"
        case .appearance: "paintbrush.fill"
        case .behavior: "slider.horizontal.3"
        case .search: "magnifyingglass"
        case .keys: "keyboard.fill"
        case .about: "info"
        }
    }

    var tint: Color {
        switch self {
        case .general: .gray
        case .appearance: .pink
        case .behavior: .indigo
        case .search: .blue
        case .keys: .orange
        case .about: .teal
        }
    }

    /// Extra words the sidebar search matches on.
    var keywords: String {
        switch self {
        case .general: "leader key trigger launch login dock menu bar position screen modifier tap hold shortcut permission accessibility input monitoring"
        case .appearance: "panel theme glass frosted solid size font accent color light dark opacity transparent animation motion reduce look"
        case .behavior: "apps cheatsheet hide cycle pause tab last app window switch"
        case .search: "history delay results remember forget rank type"
        case .keys: "editor tree groups apps actions config yaml file reload location issues"
        case .about: "version"
        }
    }

    var sectionTitle: String {
        switch self {
        case .general, .appearance, .behavior, .search: "Settings"
        case .keys: "Config"
        case .about: "LeadKey"
        }
    }

    /// Pages sit in groups, separated by a gap in the sidebar.
    static let groups: [[SettingsTab]] = [[.general, .appearance, .behavior, .search], [.keys], [.about]]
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
                List(selection: $navigation.selection) {
                    ForEach(matches, id: \.first) { group in
                        Section(group.first?.sectionTitle ?? "") {
                            ForEach(group) { SidebarRow(tab: $0).tag($0) }
                        }
                    }
                }
                .listStyle(.sidebar)
                .labelStyle(.titleAndIcon)
            }
            .searchable(text: $query, placement: .sidebar, prompt: "Search")
            .toolbar(removing: .sidebarToggle)
            .navigationSplitViewColumnWidth(min: 200, ideal: 200, max: 200)
        } detail: {
            detail
        }
        .navigationTitle(navigation.selection.title)
        .onChange(of: query) { _, _ in
            if let first = matches.first?.first, !matches.joined().contains(navigation.selection) {
                navigation.selection = first
            }
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch navigation.selection {
        case .general: GeneralSettingsView(preferences: model.preferences, trigger: model.trigger)
        case .appearance: AppearanceSettingsView(preferences: model.preferences)
        case .behavior: BehaviorSettingsView(preferences: model.preferences)
        case .search: SearchSettingsView(preferences: model.preferences)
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
        } icon: {
            Image(systemName: tab.symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(tab.tint.gradient, in: .rect(cornerRadius: 5.5))
        }
    }
}
