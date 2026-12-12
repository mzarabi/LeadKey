import KeyboardShortcuts
import SwiftUI

struct TriggerSettingsView: View {
    @Bindable var preferences: Preferences
    let trigger: TriggerManager

    var body: some View {
        Form {
            Section {
                Picker("Leader key", selection: $preferences.triggerMode) {
                    Text("Tap").tag(TriggerMode.modifierTap)
                    Text("Hold").tag(TriggerMode.modifierHold)
                    Text("Shortcut").tag(TriggerMode.shortcut)
                }
                .pickerStyle(.segmented)
            } footer: {
                Text(modeDescription)
                    .font(.caption).foregroundStyle(.secondary)
            }

            switch preferences.triggerMode {
            case .modifierTap, .modifierHold:
                Section {
                    Picker("Modifier", selection: $preferences.modifierKey) {
                        ForEach(ModifierKey.allCases) { key in
                            Text(key.displayName).tag(key)
                        }
                    }
                    if preferences.triggerMode == .modifierTap {
                        Toggle("Require a double tap", isOn: $preferences.doubleTap)
                    } else {
                        Picker("Pill position", selection: $preferences.pillPosition) {
                            ForEach(PillPosition.allCases) { Text($0.title).tag($0) }
                        }
                    }
                } footer: {
                    Text(modifierFootnote)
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
        .frame(width: 500, height: 420)
        .onAppear { trigger.refreshAccess() }
    }

    private var modeDescription: String {
        switch preferences.triggerMode {
        case .modifierTap: "Tap the modifier on its own, then type the keys in the panel."
        case .modifierHold: "Hold the modifier and type the keys while holding it. Inside a group, a small pill shows where you are, and you can let go and keep typing."
        case .shortcut: "Press a key combination, then type the keys in the panel."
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

    @ViewBuilder
    private var permissionSection: some View {
        let name = preferences.triggerMode.permissionName ?? ""
        Section("Permission") {
            if trigger.hasPermission {
                Label("\(name) is allowed", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                Label {
                    Text(permissionReason)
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

    private var permissionReason: String {
        switch preferences.triggerMode {
        case .modifierHold:
            "LeadKey needs Accessibility to take the keys you type while holding the leader, so the app in front doesn't get them."
        default:
            "LeadKey needs Input Monitoring to notice a modifier tap. It only watches key presses and never changes them."
        }
    }
}
