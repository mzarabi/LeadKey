import SwiftUI

/// The launcher: type "team" and Microsoft Teams opens. In Tap mode a double tap opens it; in
/// Hold mode holding the leader, or typing letters that aren't one of your keys, does.
struct LauncherSettingsView: View {
    @Bindable var preferences: Preferences
    @Environment(\.settingsQuery) private var query
    @State private var confirmingForget = false

    private var isHoldMode: Bool { preferences.triggerMode == .modifierHold }

    private var holdOptionsEnabled: Bool { preferences.searchEnabled && isHoldMode }

    private static let holdDelays: [Double] = [0.3, 0.5, 0.8, 1, 1.5, 2]

    /// The usual delays, plus a value saved earlier that isn't one of them.
    private var delayOptions: [Double] {
        Array(Set(Self.holdDelays + [preferences.searchDelay])).sorted()
    }

    var body: some View {
        SettingsPage {
            SettingsSection(
                title: "Launcher",
                subtitle: description
            ) {
                SettingsRow(.searchEnabled, subtitle: isHoldMode ? "Your keys then run when you let go of the modifier." : nil) {
                    SettingsSwitch(isOn: $preferences.searchEnabled)
                }
            }
            // A search can land here in Tap mode, so it still finds these, dimmed.
            if isHoldMode || !query.isEmpty {
                SettingsSection(title: "Hold mode") {
                    SettingsRow(.launcherOnHold) {
                        Picker("", selection: $preferences.launcherHoldDelay) {
                            Text("Never").tag(Double?.none)
                            ForEach(delayOptions, id: \.self) { delay in
                                Text(delay == 0 ? "Immediately" : "\(delay, format: .number.precision(.fractionLength(1))) s")
                                    .tag(Double?.some(delay))
                            }
                        }
                        .labelsHidden()
                        .settingsMenu()
                    }
                    SettingsRow(.launcherOnTyping) {
                        Picker("", selection: $preferences.launcherTypingLetters) {
                            Text("Never").tag(Int?.none)
                            ForEach(Array(Preferences.launcherLettersRange), id: \.self) { count in
                                Text(count == 1 ? "1 letter" : "\(count) letters").tag(Int?.some(count))
                            }
                        }
                        .labelsHidden()
                        .settingsMenu()
                    }
                }
                .settingsEnabled(holdOptionsEnabled)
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
        .animation(.default, value: preferences.triggerMode)
        .confirmationDialog("Forget what you've picked?", isPresented: $confirmingForget) {
            Button("Forget", role: .destructive) { SearchHistory.shared.clear() }
        } message: {
            Text("Search results go back to their default order. This can't be undone.")
        }
    }

    private var description: String {
        let open = isHoldMode
            ? "Hold the modifier, type \"team\", and let go."
            : "Tap the modifier twice, type \"team\", and press Return."
        return "Open apps and System Settings pages without giving them a key. \(open) Your keys always come first."
    }
}
