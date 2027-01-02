import SwiftUI

/// Search: type "team" and Microsoft Teams opens. A double tap of the leader opens it.
struct SearchSettingsView: View {
    @Bindable var preferences: Preferences
    @State private var confirmingForget = false

    var body: some View {
        SettingsPage {
            SettingsSection(
                title: "Search",
                subtitle: description
            ) {
                SettingsRow(.searchEnabled) {
                    SettingsSwitch(isOn: $preferences.searchEnabled)
                }
            }
            SettingsSection(title: "Matching") {
                SettingsRow(.searchMatching, subtitle: matchingDescription) {
                    Picker("", selection: $preferences.searchMatching) {
                        ForEach(SearchMatching.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
            }
            .settingsEnabled(preferences.searchEnabled)
            SettingsSection(title: "History") {
                SettingsRow(.searchHistory) {
                    SettingsSwitch(isOn: $preferences.searchHistoryEnabled)
                }
                SettingsRow(.forgetHistory) {
                    Button("Forget…") { confirmingForget = true }
                }
            }
            .settingsEnabled(preferences.searchEnabled)
        }
        .confirmationDialog("Forget what you've picked?", isPresented: $confirmingForget) {
            Button("Forget", role: .destructive) { SearchHistory.shared.clear() }
        } message: {
            Text("Search results go back to their default order. This can't be undone.")
        }
    }

    private var matchingDescription: String {
        switch preferences.searchMatching {
        case .loose: "Your letters can be anywhere in a name, in order: \"sea\" finds Screen Sharing."
        case .balanced: "Each run of letters starts a word: \"mt\" finds Microsoft Teams, \"sea\" finds Search."
        case .strict: "What you type must appear in the name as typed: \"sea\" finds Search and Research."
        }
    }

    private var description: String {
        "Open apps and System Settings pages without giving them a key. Tap the modifier twice, type \"team\", and press Return. Your keys always come first."
    }
}
