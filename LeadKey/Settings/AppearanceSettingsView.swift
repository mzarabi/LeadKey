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
                SettingsRow(title: "Appearance", subtitle: "Light or dark for the panel, regardless of macOS.") {
                    Picker("", selection: $preferences.colorScheme) {
                        ForEach(ColorSchemeOverride.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 200)
                }
                SettingsRow(title: "Accent color", subtitle: "Highlights on keys, groups and the selected result.") {
                    Picker("", selection: $preferences.panelAccent) {
                        ForEach(PanelAccent.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .frame(width: 140)
                }
            }
            SettingsSection(title: "Text") {
                SettingsRow(title: "Size", subtitle: "Scales the text and the width of the cheatsheet and search.") {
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
                    .frame(width: 140)
                }
            }
            SettingsSection(title: "Panel") {
                SettingsRow(title: "Opacity", subtitle: "Make the pill, cheatsheet and search results more see-through.") {
                    HStack {
                        Slider(value: $preferences.panelOpacity, in: 0.5...1, step: 0.05)
                            .frame(width: 140)
                        Text(preferences.panelOpacity, format: .percent.precision(.fractionLength(0)))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 44, alignment: .trailing)
                    }
                }
                SettingsRow(title: "Reduce animations", subtitle: "Fade the panel in and out instead of springing. Always on when macOS Reduce Motion is on.") {
                    Toggle("", isOn: $preferences.reduceAnimations)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
            }

            SettingsSection(title: "Where") {
                SettingsRow(title: "Position") {
                    Picker("", selection: $preferences.panelPosition) {
                        ForEach(PanelPosition.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
                SettingsRow(title: "Screen") {
                    Picker("", selection: $preferences.panelScreen) {
                        Text("Screen with the pointer").tag(PanelScreen.mouse)
                        Text("Primary screen").tag(PanelScreen.primary)
                    }
                    .labelsHidden()
                    .fixedSize()
                }
            }
        }
    }
}
