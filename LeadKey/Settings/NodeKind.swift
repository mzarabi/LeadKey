import SwiftUI

/// What a key does, as far as colour and wording go. One place so the map, list and panel agree.
enum NodeKind: CaseIterable, Identifiable {
    case app, link, folder, command, group

    var id: Self { self }

    init(_ node: Node) {
        switch node.content {
        case .group: self = .group
        case .action(let action):
            switch action.kind {
            case .app: self = .app
            case .url: self = .link
            case .folder: self = .folder
            case .command: self = .command
            }
        }
    }

    var title: String {
        switch self {
        case .app: "App"
        case .link: "Link"
        case .folder: "Folder"
        case .command: "Command"
        case .group: "Group"
        }
    }

    var color: Color {
        switch self {
        case .app: .blue
        case .link: .green
        case .folder: .orange
        case .command: .purple
        case .group: .pink
        }
    }
}
