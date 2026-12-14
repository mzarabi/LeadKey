import Foundation

/// Commands accepted through the `leadkey://` URL scheme.
///
///     leadkey://activate
///     leadkey://hide
///     leadkey://reload
///     leadkey://settings
///     leadkey://navigate?keys=o,m            (runs the action at the end, if URL actions are allowed)
///     leadkey://navigate?keys=o&execute=false (only navigates)
nonisolated enum URLCommand: Equatable, Sendable {
    /// The longest key sequence `navigate` accepts; real trees are a few levels deep.
    static let maxKeys = 32

    case activate
    case hide
    case reload
    case settings
    case navigate(keys: [String], execute: Bool)

    init?(url: URL) {
        guard url.scheme?.lowercased() == "leadkey",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else { return nil }

        let name = (components.host ?? components.path)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            .lowercased()
        let query = Dictionary(
            (components.queryItems ?? []).map { ($0.name, $0.value ?? "") },
            uniquingKeysWith: { _, last in last }
        )

        switch name {
        case "activate": self = .activate
        case "hide": self = .hide
        case "reload", "config-reload": self = .reload
        case "settings": self = .settings
        case "navigate":
            let keys = (query["keys"] ?? "")
                .split(separator: ",", omittingEmptySubsequences: true)
                .map(String.init)
            guard !keys.isEmpty, keys.count <= Self.maxKeys else { return nil }
            self = .navigate(keys: keys, execute: query["execute"] != "false")
        default:
            return nil
        }
    }
}
