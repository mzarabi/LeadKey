import SwiftUI

/// The launcher: type "team" and Microsoft Teams opens. In Tap mode a double tap opens it; in
/// Hold mode holding the leader, or typing letters that aren't one of your keys, does.
/// Its look is the shared one on the Appearance page.
struct LauncherSettingsView: View {
    @Bindable var preferences: Preferences

    private var holdOptionsEnabled: Bool { preferences.searchEnabled && preferences.triggerMode == .modifierHold }

    private static let holdDelays: [Double] = [0.3, 0.5, 0.8, 1, 1.5, 2]

    /// The usual delays, plus a value saved earlier that isn't one of them.
    private var delayOptions: [Double] {
        Array(Set(Self.holdDelays + [preferences.searchDelay])).sorted()
    }

    var body: some View {
        SettingsPage {
            SettingsSection(
                title: "Launcher",
                subtitle: """
                    Launch apps without giving them a key. Tap the modifier twice, type "team", and press \
                    Return. Your keys always come first.
                    """
            ) {
                SettingsRow(.searchEnabled) {
                    SettingsSwitch(isOn: $preferences.searchEnabled)
                }
            }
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
            SettingsSection(title: "History") {
                SettingsRow(.searchHistory) {
                    HStack(spacing: 12) {
                        Button("Forget") { SearchHistory.shared.clear() }
                        SettingsSwitch(isOn: $preferences.searchHistoryEnabled)
                    }
                }
            }
            .settingsEnabled(preferences.searchEnabled)
        }
        .animation(.default, value: preferences.triggerMode)
    }
}
