import SwiftUI

struct AppearanceSettingsView: View {
    @Bindable var preferences: Preferences

    var body: some View {
        SettingsPage {
            SettingsSection(title: "Look") {
                SettingsRow(.theme) {
                    Picker("", selection: $preferences.panelTheme) {
                        ForEach(PanelTheme.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 200)
                }
                SettingsRow(.colorScheme) {
                    Picker("", selection: $preferences.colorScheme) {
                        ForEach(ColorSchemeOverride.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 200)
                }
                SettingsRow(.accent) {
                    Picker("", selection: $preferences.panelAccent) {
                        ForEach(PanelAccent.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
            }
            SettingsSection(title: "Text") {
                SettingsRow(.size) {
                    Picker("", selection: $preferences.panelSize) {
                        ForEach(PanelSize.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 200)
                }
                SettingsRow(.font) {
                    Picker("", selection: $preferences.panelFont) {
                        ForEach(PanelFont.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
            }
            SettingsSection(title: "Panel") {
                SettingsRow(.opacity) {
                    SettingsSlider(value: $preferences.panelOpacity, range: Preferences.opacityRange, step: 0.05) {
                        Text(preferences.panelOpacity, format: .percent.precision(.fractionLength(0)))
                    }
                }
                SettingsRow(.reduceAnimations) {
                    SettingsSwitch(isOn: $preferences.reduceAnimations)
                }
            }

            SettingsSection(title: "Where") {
                SettingsRow(.position) {
                    Picker("", selection: $preferences.panelPosition) {
                        ForEach(PanelPosition.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                SettingsRow(.screen) {
                    Picker("", selection: $preferences.panelScreen) {
                        Text("Screen with the pointer").tag(PanelScreen.mouse)
                        Text("Primary screen").tag(PanelScreen.primary)
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
            }
            SettingsSection(title: "Cheatsheet") {
                SettingsRow(.cheatsheet) {
                    SettingsSwitch(isOn: $preferences.cheatsheetAfterPause)
                }
                SettingsRow(.cheatsheetDelay) {
                    SettingsSlider(value: $preferences.cheatsheetDelay, range: 0.2...3, step: 0.1) {
                        Text("\(preferences.cheatsheetDelay, format: .number.precision(.fractionLength(1))) s")
                    }
                }
                .settingsEnabled(preferences.cheatsheetAfterPause)
            }
        }
    }
}
