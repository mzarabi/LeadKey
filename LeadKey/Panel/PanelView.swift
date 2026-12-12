import SwiftUI

struct PanelView: View {
    let state: PanelState

    var body: some View {
        Group {
            if state.showCheatsheet { cheatsheet } else { pill }
        }
        .modifier(Shake(progress: CGFloat(state.rejectCount)))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: state.alignment)
        .padding(.vertical, 12)
    }

    /// Where you are: the leader symbol and the groups entered so far.
    private var pill: some View {
        Breadcrumbs(symbol: state.leaderSymbol, path: state.path)
            .padding(.leading, 6)
            .padding(.trailing, 14)
            .padding(.vertical, 6)
            .glassEffect(.regular, in: .capsule)
            .shadow(color: .black.opacity(0.15), radius: 16, y: 6)
            .padding(24)
    }

    /// Everything you can press at the current level.
    private var cheatsheet: some View {
        VStack(alignment: .leading, spacing: 0) {
            Breadcrumbs(symbol: state.leaderSymbol, path: state.path)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            Divider().padding(.horizontal, 8)
            Cheatsheet(items: state.items)
                .padding(10)
        }
        .frame(width: state.items.count > 8 ? 600 : 340, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
        .shadow(color: .black.opacity(0.15), radius: 20, y: 8)
        .padding(24)
        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: state.alignment.unitPoint)))
    }
}

/// Leader symbol followed by the groups navigated into: ⌘ › Open › Web
private struct Breadcrumbs: View {
    let symbol: String
    let path: [Node]

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .frame(width: 26, height: 24)
                .background(.tint.opacity(0.2), in: .rect(cornerRadius: 6))
                .foregroundStyle(.tint)

            if path.isEmpty {
                Text("LeadKey")
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(path.enumerated()), id: \.offset) { index, node in
                if index > 0 {
                    Image(systemName: "chevron.compact.right")
                        .foregroundStyle(.tertiary)
                }
                Text(node.displayLabel)
                    .fontWeight(index == path.count - 1 ? .semibold : .regular)
                    .foregroundStyle(index == path.count - 1 ? .primary : .secondary)
            }
        }
        .font(.system(size: 14))
        .lineLimit(1)
    }
}

private struct Cheatsheet: View {
    let items: [Node]

    var body: some View {
        if items.isEmpty {
            Text("This group is empty.")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
        } else {
            let columns = Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .leading),
                                count: items.count > 8 ? 2 : 1)
            LazyVGrid(columns: columns, alignment: .leading, spacing: 2) {
                ForEach(items) { ItemRow(node: $0) }
            }
        }
    }
}

private struct ItemRow: View {
    let node: Node

    var body: some View {
        HStack(spacing: 10) {
            KeyCap(key: node.key, emphasized: node.isGroup)
            NodeIcon(node: node)
                .frame(width: 20, height: 20)
            Text(node.displayLabel)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 4)
            if node.isGroup {
                Text("\(node.children.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .font(.system(size: 13))
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .contentShape(.rect)
    }
}

struct KeyCap: View {
    let key: String
    var emphasized = false

    var body: some View {
        Text(key == " " ? "␣" : key)
            .font(.system(size: 12, weight: .semibold, design: .monospaced))
            .frame(minWidth: 22, minHeight: 22)
            .padding(.horizontal, 2)
            .background(
                emphasized ? AnyShapeStyle(.tint.opacity(0.18)) : AnyShapeStyle(.quaternary),
                in: .rect(cornerRadius: 6)
            )
            .foregroundStyle(emphasized ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
    }
}

/// Horizontal shake used when a key doesn't match anything.
private struct Shake: GeometryEffect {
    var progress: CGFloat

    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    nonisolated func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 5 * sin(progress * .pi * 4), y: 0))
    }
}

private extension Alignment {
    var unitPoint: UnitPoint {
        UnitPoint(
            x: horizontal == .leading ? 0 : horizontal == .trailing ? 1 : 0.5,
            y: vertical == .top ? 0 : vertical == .bottom ? 1 : 0.5
        )
    }
}
