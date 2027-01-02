import SwiftUI

/// The launcher: type "team" and Microsoft Teams opens. A double tap of the leader opens it.
struct LauncherSettingsView: View {
    @Bindable var preferences: Preferences
    @State private var confirmingForget = false

    var body: some View {
        SettingsPage {
            SettingsSection(
                title: "Launcher",
                subtitle: description
            ) {
                SettingsRow(.searchEnabled) {
                    SettingsSwitch(isOn: $preferences.searchEnabled)
                }
            }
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

    private var description: String {
        "Open apps and System Settings pages without giving them a key. Tap the modifier twice, type \"team\", and press Return. Your keys always come first."
    }
}
