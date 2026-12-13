import SwiftUI

/// The Leader Key page: how it's triggered, plus search when the trigger is Hold.
struct LeaderKeySettingsView: View {
    @Bindable var preferences: Preferences
    let trigger: TriggerManager

    var body: some View {
        SettingsPage {
            LeaderKeySettingsSections(preferences: preferences, trigger: trigger)
            SettingsSection(title: "Apps") {
                SettingsRow(
                    title: "App key when the app is in front",
                    subtitle: "Hide the app, or bring its next window forward."
                ) {
                    Picker("", selection: $preferences.sameAppBehavior) {
                        ForEach(SameAppBehavior.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
            }
            SettingsSection(title: "Tab") {
                SettingsRow(
                    title: "Tab while holding the leader key",
                    subtitle: "Switch to the last app, or cycle the front app's windows."
                ) {
                    Picker("", selection: $preferences.tabBehavior) {
                        ForEach(TabBehavior.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
            }
            .disabled(preferences.triggerMode != .modifierHold)
            .opacity(preferences.triggerMode == .modifierHold ? 1 : 0.4)
            SettingsSection(title: "Panel") {
                SettingsRow(title: "Leader key again") {
                    Picker("", selection: $preferences.reactivateBehavior) {
                        Text("Closes LeadKey").tag(ReactivateBehavior.hide)
                        Text("Goes back to the top").tag(ReactivateBehavior.reset)
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
            }
            SearchSettingsSection(preferences: preferences)
                .disabled(preferences.triggerMode != .modifierHold)
                .opacity(preferences.triggerMode == .modifierHold ? 1 : 0.4)
        }
        .animation(.default, value: preferences.triggerMode)
    }
}

/// The trigger sections of the Leader Key page.
struct LeaderKeySettingsSections: View {
    @Bindable var preferences: Preferences
    let trigger: TriggerManager

    var body: some View {
        Group {
            SettingsSection(title: "Leader key") {
                SettingsRow(title: "Trigger", subtitle: modeDescription, controlAlignment: .top) {
                    Picker("", selection: $preferences.triggerMode) {
                        Text("Tap").tag(TriggerMode.modifierTap)
                        Text("Hold").tag(TriggerMode.modifierHold)
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .fixedSize()
                }
            }

            SettingsSection {
                SettingsRow(title: "Modifier", subtitle: modifierFootnote) {
                    Picker("", selection: $preferences.modifierKey) {
                        ForEach(ModifierKey.allCases) { Text($0.displayName).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                SettingsRow(title: "Require a double tap") {
                    Toggle("", isOn: $preferences.doubleTap)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
                .disabled(preferences.triggerMode != .modifierTap)
                .opacity(preferences.triggerMode == .modifierTap ? 1 : 0.4)
            }
        }
    }

    private var modeDescription: String {
        switch preferences.triggerMode {
        case .modifierTap: "Tap the modifier, then type the keys."
        case .modifierHold: "Hold the modifier, type, let go. Also unlocks search."
        }
    }

    private var modifierFootnote: String {
        switch preferences.triggerMode {
        case .modifierHold:
            "Your keys go to LeadKey, not the app in front."
        default:
            "Using it in a shortcut, like ⌘C, won't trigger it."
        }
    }
}

/// Shows whether the permission the current trigger needs is granted. Nothing for Shortcut.
struct PermissionSettingsSection: View {
    let preferences: Preferences
    let trigger: TriggerManager

    var body: some View {
        let name = preferences.triggerMode.permissionName
        do {
            SettingsSection(title: "Permission") {
                if trigger.hasPermission {
                    SettingsRow(title: name) {
                        Label("Granted", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                } else {
                    SettingsRow(
                        title: name,
                        subtitle: permissionReason + " Still stuck? Reopen LeadKey."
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
            "Needed to take your keys while you hold the leader."
        case .modifierTap:
            "Needed to notice a modifier tap."
        }
    }
}
