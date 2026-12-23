import SwiftUI

enum SettingsTab: Int, CaseIterable, Identifiable {
    case general, leaderKey, launcher, appearance, keys, about

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .leaderKey: "Leader Key"
        case .general: "General"
        case .appearance: "Appearance"
        case .launcher: "Launcher"
        case .keys: "Keys"
        case .about: "About"
        }
    }

    var symbol: String {
        switch self {
        case .leaderKey: "command"
        case .general: "gearshape.fill"
        case .appearance: "paintbrush.fill"
        case .launcher: "magnifyingglass"
        case .keys: "keyboard.fill"
        case .about: "info"
        }
    }

    var tint: Color {
        switch self {
        case .leaderKey: .blue
        case .general: .gray
        case .appearance: .pink
        case .launcher: .purple
        case .keys: .orange
        case .about: .teal
        }
    }

    var keywords: String {
        switch self {
        case .leaderKey, .general, .appearance, .launcher: ""
        case .keys: "editor tree groups apps actions config yaml file reload location issues"
        case .about: "version"
        }
    }

    var sectionTitle: String {
        switch self {
        case .leaderKey, .general, .appearance, .launcher: "Settings"
        case .keys: "Config"
        case .about: "LeadKey"
        }
    }

    static let groups: [[SettingsTab]] = [[.general, .leaderKey, .launcher, .appearance], [.keys], [.about]]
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
            .map { $0.filter { $0.matches(text) } }
            .filter { !$0.isEmpty }
    }

    private var text: String { query.trimmingCharacters(in: .whitespaces) }

    private func pageQuery(for tab: SettingsTab) -> String {
        tab.titleMatches(text) ? "" : text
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
                .environment(\.settingsQuery, pageQuery(for: navigation.selection))
        }
        .navigationTitle(navigation.selection.title)
        .onChange(of: query) { _, _ in
            if let first = matches.first?.first, !matches.joined().contains(navigation.selection) {
                navigation.selection = first
            }
        }
    }

    private var detail: some View { page(for: navigation.selection) }

    @ViewBuilder
    private func page(for tab: SettingsTab) -> some View {
        switch tab {
        case .leaderKey: LeaderKeySettingsView(preferences: model.preferences, trigger: model.trigger)
        case .general: GeneralSettingsView(preferences: model.preferences, trigger: model.trigger)
        case .appearance: AppearanceSettingsView(preferences: model.preferences)
        case .launcher: LauncherSettingsView(preferences: model.preferences)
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
