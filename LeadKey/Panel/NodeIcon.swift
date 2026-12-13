import AppKit
import SwiftUI

/// Icon for a node: the custom `icon` if set, otherwise the app/folder icon or a symbol for the kind.
struct NodeIcon: View {
    let node: Node

    var body: some View {
        if let custom = node.icon, !custom.isEmpty {
            if custom.contains("/"), let image = IconCache.image(atPath: expandTilde(custom)) {
                Image(nsImage: image).resizable().scaledToFit()
            } else {
                symbol(custom)
            }
        } else {
            switch node.content {
            case .group:
                symbol("square.stack.fill")
            case .action(let action):
                switch action.kind {
                case .app:
                    if let image = IconCache.appIcon(for: action.value) {
                        Image(nsImage: image).resizable().scaledToFit()
                    } else {
                        symbol("app.dashed")
                    }
                case .folder:
                    Image(nsImage: IconCache.fileIcon(atPath: expandTilde(action.value)))
                        .resizable().scaledToFit()
                case .url:
                    symbol("globe")
                case .shortcut:
                    symbol("wand.and.stars")
                case .system:
                    symbol(SystemAction.named(action.value)?.symbol ?? "gearshape")
                }
            }
        }
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 14))
            .foregroundStyle(.secondary)
    }
}

/// Workspace icon lookups are slowish, so cache them for the life of the app.
enum IconCache {
    private static var cache: [String: NSImage] = [:]

    static func appIcon(for value: String) -> NSImage? {
        if let cached = cache["app:" + value] { return cached }
        guard let url = AppResolver.url(for: value) else { return nil }
        let image = NSWorkspace.shared.icon(forFile: url.path)
        cache["app:" + value] = image
        return image
    }

    static func fileIcon(atPath path: String) -> NSImage {
        if let cached = cache["file:" + path] { return cached }
        let image = NSWorkspace.shared.icon(forFile: path)
        cache["file:" + path] = image
        return image
    }

    static func image(atPath path: String) -> NSImage? {
        if let cached = cache["image:" + path] { return cached }
        guard let image = NSImage(contentsOfFile: path) else { return nil }
        cache["image:" + path] = image
        return image
    }
}
