import SwiftUI

/// How the panel looks and moves.
struct AppearanceSettingsView: View {
    @Bindable var preferences: Preferences

    var body: some View {
        SettingsPage {
            SettingsSection(title: "Look") {
                SettingsRow(title: "Theme", subtitle: "What the panel is made of.") {
                    Picker("", selection: $preferences.panelTheme) {
                        ForEach(PanelTheme.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 200)
                }
                SettingsRow(title: "Appearance", subtitle: "Light or dark, regardless of macOS.") {
                    Picker("", selection: $preferences.colorScheme) {
                        ForEach(ColorSchemeOverride.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 200)
                }
                SettingsRow(title: "Accent color", subtitle: "Highlights keys, groups and results.") {
                    Picker("", selection: $preferences.panelAccent) {
                        ForEach(PanelAccent.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
            }
            SettingsSection(title: "Text") {
                SettingsRow(title: "Size", subtitle: "Scales text and panel width.") {
                    Picker("", selection: $preferences.panelSize) {
                        ForEach(PanelSize.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 200)
                }
                SettingsRow(title: "Font") {
                    Picker("", selection: $preferences.panelFont) {
                        ForEach(PanelFont.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
            }
            SettingsSection(title: "Panel") {
                SettingsRow(title: "Opacity", subtitle: "Make the panel more see-through.") {
                    SettingsSlider(value: $preferences.panelOpacity, range: Preferences.opacityRange, step: 0.05) {
                        Text(preferences.panelOpacity, format: .percent.precision(.fractionLength(0)))
                    }
                }
                SettingsRow(title: "Reduce animations", subtitle: "Fade instead of spring. Follows macOS Reduce Motion.") {
                    SettingsSwitch(isOn: $preferences.reduceAnimations)
                }
            }

            SettingsSection(title: "Where") {
                SettingsRow(title: "Position") {
                    Picker("", selection: $preferences.panelPosition) {
                        ForEach(PanelPosition.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                SettingsRow(title: "Screen") {
                    Picker("", selection: $preferences.panelScreen) {
                        Text("Screen with the pointer").tag(PanelScreen.mouse)
                        Text("Primary screen").tag(PanelScreen.primary)
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
            }
            SettingsSection(title: "Cheatsheet") {
                SettingsRow(
                    title: "Show cheatsheet after a pause",
                    subtitle: "Show what you can press after a pause. ? toggles it any time."
                ) {
                    SettingsSwitch(isOn: $preferences.cheatsheetAfterPause)
                }
                SettingsRow(title: "Pause") {
                    SettingsSlider(value: $preferences.cheatsheetDelay, range: 0.2...3, step: 0.1) {
                        Text("\(preferences.cheatsheetDelay, format: .number.precision(.fractionLength(1))) s")
                    }
                }
                .settingsEnabled(preferences.cheatsheetAfterPause)
            }
        }
    }
}
