import Carbon.HIToolbox
import SwiftUI

/// The Mac's current keyboard layout as four physical rows, so the map matches what's under
/// your fingers (QWERTZ, AZERTY and so on), not a fixed QWERTY.
enum KeyboardLayoutRows {
    private static let keyCodes: [[UInt16]] = [
        [18, 19, 20, 21, 23, 22, 26, 28, 25, 29, 27, 24],
        [12, 13, 14, 15, 17, 16, 32, 34, 31, 35, 33, 30],
        [0, 1, 2, 3, 5, 4, 38, 40, 37, 41, 39],
        [6, 7, 8, 9, 11, 45, 46, 43, 47, 44],
    ]
    /// How far each row is pushed in, in key widths, like a real keyboard.
    static let indents: [CGFloat] = [0, 0.5, 0.75, 1.25]

    private static let fallback = ["1234567890-=", "qwertyuiop[]", "asdfghjkl;'", "zxcvbnm,./"]

    private static var cached: [[String]]?
    private static var observer: (any NSObjectProtocol)?

    /// The rows for the current layout. Computed once and refreshed when the input source changes.
    static func current() -> [[String]] {
        if let cached { return cached }
        if observer == nil {
            observer = DistributedNotificationCenter.default().addObserver(
                forName: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
                object: nil, queue: .main
            ) { _ in
                MainActor.assumeIsolated { cached = nil }
            }
        }
        let rows = compute()
        cached = rows
        return rows
    }

    /// Every key on the map, for telling which configured keys aren't on it.
    static var allKeys: Set<String> { Set(current().joined()) }

    private static func compute() -> [[String]] {
        guard let layout = unicodeLayout() else { return fallback.map { $0.map(String.init) } }
        return keyCodes.enumerated().map { rowIndex, codes in
            let backup = Array(fallback[rowIndex]).map(String.init)
            return codes.enumerated().map { index, code in
                translate(code, layout: layout) ?? backup[index]
            }
        }
    }

    private static func unicodeLayout() -> Data? {
        let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource().takeRetainedValue()
        guard let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        return Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
    }

    /// The character a key types on its own, or `nil` for dead keys and anything unprintable.
    private static func translate(_ code: UInt16, layout: Data) -> String? {
        layout.withUnsafeBytes { buffer -> String? in
            guard let base = buffer.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return nil }
            var deadKeys: UInt32 = 0
            var length = 0
            var chars = [UniChar](repeating: 0, count: 4)
            let status = UCKeyTranslate(
                base, code, UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeys, chars.count, &length, &chars
            )
            guard status == noErr, length == 1,
                  let scalar = Unicode.Scalar(chars[0]), !scalar.properties.isWhitespace,
                  scalar.value > 32, scalar.value != 127 else { return nil }
            return String(scalar).lowercased()
        }
    }
}

struct KeyboardMapView: View {
    static var rows: [[String]] { KeyboardLayoutRows.current() }
    static var allKeys: Set<String> { KeyboardLayoutRows.allKeys }

    let nodes: [Node]
    let levelPath: [String]
    let selected: String?
    let adding: String?
    let matches: (Node) -> Bool
    let onDelete: (Node) -> Void
    let onDrop: (_ source: [String], _ key: String) -> Void
    let onPick: (_ key: String, _ node: Node?) -> Void
    let onEnter: (Node) -> Void
    let popoverContent: (String, Node?) -> AnyView
    let onDismissPopover: () -> Void

    @State private var width: CGFloat = 520
    private let gap: CGFloat = 8

    var body: some View {
        let rows = Self.rows
        let unit = keyWidth(rows: rows)
        VStack(alignment: .leading, spacing: gap) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, keys in
                HStack(spacing: gap) {
                    ForEach(keys, id: \.self) { key in
                        let node = nodes.first { $0.key == key }
                        MapKey(
                            key: key, node: node, path: levelPath + [key], size: CGSize(width: unit, height: unit * 1.12),
                            isActive: key == selected || key == adding,
                            dimmed: node.map { !matches($0) } ?? false,
                            onDelete: { if let node { onDelete(node) } },
                            onDrop: { onDrop($0, key) },
                            onPick: { onPick(key, node) },
                            onEnter: { if let node, node.isGroup { onEnter(node) } },
                            popoverContent: popoverContent,
                            onDismissPopover: onDismissPopover
                        )
                    }
                }
                .padding(.leading, KeyboardLayoutRows.indents[index] * (unit + gap))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    /// The largest key that lets the widest row fit the available width.
    private func keyWidth(rows: [[String]]) -> CGFloat {
        let fits = rows.enumerated().map { index, keys -> CGFloat in
            let slots = CGFloat(keys.count) + KeyboardLayoutRows.indents[index]
            return (width - gap * (slots - 1)) / slots
        }
        return max(30, min(fits.min() ?? 60, 66))
    }
}

private struct MapKey: View {
    let key: String
    let node: Node?
    let path: [String]
    let size: CGSize
    let isActive: Bool
    let dimmed: Bool
    let onDelete: () -> Void
    let onDrop: ([String]) -> Void
    let onPick: () -> Void
    let onEnter: () -> Void
    let popoverContent: (String, Node?) -> AnyView
    let onDismissPopover: () -> Void

    @State private var dropTarget = false

    private var hint: String? {
        guard dropTarget else { return nil }
        guard let node else { return "Move here" }
        return node.isGroup ? "Move inside" : "Make group"
    }

    private var tint: Color { node.map { NodeKind($0).color } ?? .accentColor }

    var body: some View {
        Button(action: onPick) {
            VStack(spacing: 2) {
                Text(key.uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(node == nil ? Color.secondary.opacity(0.7) : tint)
                if let node {
                    NodeIcon(node: node)
                        .frame(width: 20, height: 20)
                    Text(node.displayLabel)
                        .font(.system(size: 9.5, weight: .medium))
                        // Small keys only have the height for one line.
                        .lineLimit(size.height >= 62 ? 2 : 1)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.85)
                        .frame(maxWidth: size.width - 6)
                } else {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.tertiary)
                        .frame(height: 20)
                }
            }
            .frame(width: size.width, height: size.height)
            .background(fill, in: .rect(cornerRadius: 13))
            .overlay(border)
            .overlay(alignment: .topTrailing) {
                if node?.isGroup == true {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 8, weight: .heavy))
                        .foregroundStyle(tint)
                        .padding(7)
                }
            }
            .contentShape(.rect(cornerRadius: 13))
        }
        .buttonStyle(.plain)
        .popover(
            isPresented: Binding(get: { isActive }, set: { if !$0 { onDismissPopover() } }),
            arrowEdge: .bottom
        ) { popoverContent(key, node) }
        .overlay(alignment: .bottom) {
            if let hint {
                Text(hint)
                    .font(.system(size: 9, weight: .semibold))
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Color.accentColor, in: .capsule)
                    .foregroundStyle(.white)
                    .offset(y: 8)
                    .allowsHitTesting(false)
            }
        }
        .opacity(dimmed ? 0.3 : 1)
        .contextMenu {
            if let node {
                Button("Edit…", action: onPick)
                if node.isGroup { Button("Open Group", action: onEnter) }
                Divider()
                Button("Delete", role: .destructive, action: onDelete)
            }
        }
        .modifier(DragSource(path: node == nil ? nil : path))
        .dropDestination(for: String.self) { items, _ in
            guard let source = items.first.flatMap(DragPath.decode), source != path else { return false }
            onDrop(source)
            return true
        } isTargeted: { dropTarget = $0 }
        .simultaneousGesture(TapGesture(count: 2).onEnded(onEnter))
        .accessibilityLabel(node.map { "Key \(key), \($0.displayLabel)" } ?? "Assign key \(key)")
        .help(node?.isGroup == true ? "Double-click to look inside" : node?.displayLabel ?? "Assign key \(key.uppercased())")
    }

    private var fill: Color {
        if dropTarget { return Color.accentColor.opacity(0.25) }
        if node != nil { return tint.opacity(isActive ? 0.28 : 0.14) }
        return isActive ? Color.accentColor.opacity(0.16) : .clear
    }

    @ViewBuilder
    private var border: some View {
        let shape = RoundedRectangle(cornerRadius: 13)
        if node != nil {
            shape.strokeBorder(tint.opacity(isActive ? 1 : 0.35), lineWidth: isActive ? 2 : 1)
        } else {
            shape.strokeBorder(
                isActive ? Color.accentColor : Color.secondary.opacity(0.35),
                style: StrokeStyle(lineWidth: isActive ? 2 : 1, dash: isActive ? [] : [4, 3])
            )
        }
    }
}

struct KindLegend: View {
    var body: some View {
        HStack(spacing: 16) {
            ForEach(NodeKind.allCases) { kind in
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 3).fill(kind.color).frame(width: 9, height: 9)
                    Text(kind.title)
                }
            }
            Spacer()
            Text("Dashed keys are free")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}

/// Makes a key draggable only when it has something assigned.
private struct DragSource: ViewModifier {
    let path: [String]?

    func body(content: Content) -> some View {
        if let path {
            content.draggable(DragPath.encode(path))
        } else {
            content
        }
    }
}

struct OtherKeysStrip: View {
    let nodes: [Node]
    let levelPath: [String]
    let selected: String?
    let matches: (Node) -> Bool
    let onPick: (Node) -> Void
    let onDrop: (_ source: [String], _ key: String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Other keys").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            FlowLayout(spacing: 8) {
                ForEach(nodes) { node in
                    let kind = NodeKind(node)
                    Button { onPick(node) } label: {
                        HStack(spacing: 6) {
                            Text(node.key == " " ? "␣" : node.key)
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundStyle(kind.color)
                            NodeIcon(node: node).frame(width: 16, height: 16)
                            Text(node.displayLabel).font(.system(size: 11, weight: .medium)).lineLimit(1)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(kind.color.opacity(node.key == selected ? 0.28 : 0.14), in: .capsule)
                        .overlay(Capsule().strokeBorder(kind.color.opacity(node.key == selected ? 1 : 0.35)))
                    }
                    .buttonStyle(.plain)
                    .opacity(matches(node) ? 1 : 0.3)
                    .draggable(DragPath.encode(levelPath + [node.key]))
                    .dropDestination(for: String.self) { items, _ in
                        guard let source = items.first.flatMap(DragPath.decode), source != levelPath + [node.key] else { return false }
                        onDrop(source, node.key)
                        return true
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? 600, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(width: bounds.width, subviews: subviews)
        for (index, origin) in result.origins.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y), proposal: .unspecified)
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> (size: CGSize, origins: [CGPoint]) {
        var origins: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { x = 0; y += rowHeight + spacing; rowHeight = 0 }
            origins.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return (CGSize(width: width, height: y + rowHeight), origins)
    }
}
