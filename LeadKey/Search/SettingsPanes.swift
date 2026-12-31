import Foundation

nonisolated struct SettingsPane: Hashable, Sendable {
    let id: String
    let name: String
    var url: String { "x-apple.systempreferences:" + id }
}

/// The pages of System Settings, read from macOS so the list follows the installed version.
nonisolated enum SettingsPanes {
    private static let folder = URL(filePath: "/System/Library/ExtensionKit/Extensions")
    private static let extensionPoint = "com.apple.Settings.extension.ui"

    /// Extensions that aren't a page you can open.
    private static let hidden: Set<String> = [
        "com.apple.HeadphoneSettings", "com.apple.FollowUpSettings.FollowUpSettingsExtension",
    ]
    /// Pages whose bundle carries an internal name.
    private static let renamed = ["com.apple.Battery-Settings.extension": "Battery"]

    static func scan() -> [SettingsPane] {
        let items = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return items.compactMap { url -> SettingsPane? in
            guard let bundle = Bundle(url: url), let id = bundle.bundleIdentifier, !hidden.contains(id),
                  let attributes = bundle.infoDictionary?["EXAppExtensionAttributes"] as? [String: Any],
                  attributes["EXExtensionPointIdentifier"] as? String == extensionPoint,
                  let name = renamed[id] ?? bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            else { return nil }
            return SettingsPane(id: id, name: name)
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
