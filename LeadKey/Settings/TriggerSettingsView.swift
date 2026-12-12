import KeyboardShortcuts
import SwiftUI

struct TriggerSettingsView: View {
    @Bindable var preferences: Preferences
    let trigger: TriggerManager

    var body: some View {
        Form {
            Section {
                Picker("Leader key", selection: $preferences.triggerMode) {
                    Text("Tap a modifier").tag(TriggerMode.modifierTap)
                    Text("Shortcut").tag(TriggerMode.shortcut)
                }
                .pickerStyle(.segmented)
            }

            switch preferences.triggerMode {
            case .modifierTap:
                Section {
                    Picker("Modifier", selection: $preferences.modifierKey) {
                        ForEach(ModifierKey.allCases) { key in
                            Text(key.displayName).tag(key)
                        }
                    }
                    Toggle("Require a double tap", isOn: $preferences.doubleTap)
                } footer: {
                    Text("Press and release the key on its own. Using it in a shortcut, like ⌘C, won't open LeadKey.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                permissionSection

            case .shortcut:
                Section {
                    KeyboardShortcuts.Recorder("Shortcut", name: .activate)
                } footer: {
                    Text("Any key combination, for example ⌃Space or F12.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 500, height: 340)
        .onAppear { trigger.refreshAccess() }
    }

    @ViewBuilder
    private var permissionSection: some View {
        Section("Permission") {
            if trigger.hasInputMonitoringAccess {
                Label("Input Monitoring is allowed", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                Label {
                    Text("LeadKey needs Input Monitoring to notice a modifier tap. It only listens for key presses and never changes them.")
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.yellow)
                }
                HStack {
                    Text("If turning it on doesn't help, quit and reopen LeadKey.")
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("Open Privacy & Security…") { trigger.requestAccess() }
                }
            }
        }
    }
}
