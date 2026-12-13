import KeyboardShortcuts
import SwiftUI

/// The Leader Key page: how it's triggered, plus search when the trigger is Hold.
struct LeaderKeySettingsView: View {
    @Bindable var preferences: Preferences
    let trigger: TriggerManager

    var body: some View {
        SettingsPage {
            LeaderKeySettingsSections(preferences: preferences, trigger: trigger)
            if preferences.triggerMode == .modifierHold {
                SearchSettingsSection(preferences: preferences)
            }
        }
    }
}

/// The trigger sections of the Leader Key page.
struct LeaderKeySettingsSections: View {
    @Bindable var preferences: Preferences
    let trigger: TriggerManager

    var body: some View {
        Group {
            SettingsSection(title: "Leader key") {
                SettingsRow(title: "Trigger", subtitle: modeDescription) {
                    Picker("", selection: $preferences.triggerMode) {
                        Text("Tap").tag(TriggerMode.modifierTap)
                        Text("Hold").tag(TriggerMode.modifierHold)
                        Text("Shortcut").tag(TriggerMode.shortcut)
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .fixedSize()
                }
            }

            switch preferences.triggerMode {
            case .modifierTap, .modifierHold:
                SettingsSection {
                    SettingsRow(title: "Modifier", subtitle: modifierFootnote) {
                        Picker("", selection: $preferences.modifierKey) {
                            ForEach(ModifierKey.allCases) { Text($0.displayName).tag($0) }
                        }
                        .labelsHidden()
                        .fixedSize()
                    }
                    if preferences.triggerMode == .modifierTap {
                        SettingsRow(title: "Require a double tap") {
                            Toggle("", isOn: $preferences.doubleTap)
                                .labelsHidden()
                                .toggleStyle(.switch)
                        }
                    }
                }
            case .shortcut:
                SettingsSection {
                    SettingsRow(title: "Shortcut", subtitle: "Any key combination, for example ⌃Space or F12.") {
                        KeyboardShortcuts.Recorder("", name: .activate)
                    }
                }
            }
        }
    }

    private var modeDescription: String {
        switch preferences.triggerMode {
        case .modifierTap: "Tap the modifier on its own, then type the keys. Search is only available in Hold mode."
        case .modifierHold: "Hold the modifier and type the keys while holding it. Inside a group, a small pill shows where you are, and you can let go and keep typing. Hold mode also unlocks search."
        case .shortcut: "Press a key combination, then type the keys. Search is only available in Hold mode."
        }
    }

    private var modifierFootnote: String {
        switch preferences.triggerMode {
        case .modifierHold:
            "While you hold it, keys in your config are taken by LeadKey instead of the app in front. Other keys work as normal shortcuts."
        default:
            "Using the key in a shortcut, like ⌘C, won't open LeadKey."
        }
    }
}

/// Shows whether the permission the current trigger needs is granted. Nothing for Shortcut.
struct PermissionSettingsSection: View {
    let preferences: Preferences
    let trigger: TriggerManager

    var body: some View {
        if let name = preferences.triggerMode.permissionName {
            SettingsSection(title: "Permission") {
                if trigger.hasPermission {
                    SettingsRow(title: name) {
                        Label("Granted", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                } else {
                    SettingsRow(
                        title: name,
                        subtitle: permissionReason + " If turning it on doesn't help, quit and reopen LeadKey."
                    ) {
                        Button("Grant Access…") { trigger.requestAccess() }
                    }
                }
            }
        }
    }

    private var permissionReason: String {
        switch preferences.triggerMode {
        case .modifierHold:
            "LeadKey needs Accessibility to take the keys you type while holding the leader, so the app in front doesn't get them."
        default:
            "LeadKey needs Input Monitoring to notice a modifier tap. It only watches key presses and never changes them."
        }
    }
}
