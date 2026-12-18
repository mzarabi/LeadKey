import ApplicationServices
import SwiftUI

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
                SettingsRow(
                    title: "Switch Spaces instantly",
                    subtitle: "Skip the slide when an app is on another Space. Uses private macOS features, so an update can break it. Needs Accessibility."
                ) {
                    SettingsSwitch(isOn: $preferences.instantSpaceSwitch)
                }
                .settingsEnabled(AXIsProcessTrusted())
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
            .settingsEnabled(preferences.triggerMode == .modifierHold)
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
                .settingsEnabled(preferences.triggerMode == .modifierHold)
        }
        .animation(.default, value: preferences.triggerMode)
    }
}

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
                    SettingsSwitch(isOn: $preferences.doubleTap)
                }
                .settingsEnabled(preferences.triggerMode == .modifierTap)
            }
        }
    }

    private var modeDescription: String {
        switch preferences.triggerMode {
        case .modifierTap: "Tap the modifier, then type the keys."
        case .modifierHold: "Hold the modifier and type your keys. You can also turn on Search below."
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
