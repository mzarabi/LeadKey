import SwiftUI

struct PanelView: View {
    let state: PanelState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: state.alignment) {
            if state.isShown {
                Group {
                    switch state.mode {
                    case .search: search
                    case .cheatsheet: cheatsheet
                    case .pill: pill
                    }
                }
                .animation(.smooth(duration: 0.18), value: state.mode)
                .modifier(Shake(progress: CGFloat(state.rejectCount)))
                .transition(appearance)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: state.alignment)
        .padding(.vertical, 12)
        .environment(\.panelStyle, state.style)
        .tint(state.style.accent)
    }

    /// Panel in and out: springs in from its corner, sliding a little away from the screen edge,
    /// and fades out quickly. Only fades with Reduce Motion.
    private var appearance: AnyTransition {
        guard !reduceMotion, !state.reduceAnimations else { return .opacity }
        let anchor = state.alignment.unitPoint
        let slide: CGFloat = state.alignment.vertical == .top ? -8 : 8
        return .asymmetric(
            insertion: .opacity
                .combined(with: .scale(scale: 0.94, anchor: anchor))
                .combined(with: .offset(y: slide)),
            removal: .opacity.combined(with: .scale(scale: 0.97, anchor: anchor))
        )
    }

    /// Switching between the pill, cheatsheet and search.
    private var swap: AnyTransition {
        reduceMotion || state.reduceAnimations ? .opacity : .opacity.combined(with: .scale(scale: 0.96, anchor: state.alignment.unitPoint))
    }

    /// Where you are: the leader symbol and the groups entered so far.
    private var pill: some View {
        Breadcrumbs(symbol: nil, path: state.path)
            .padding(.horizontal, 18)
            .padding(.vertical, 9)
            .panelSurface(in: .capsule)
            .shadow(color: .black.opacity(0.15), radius: 16, y: 6)
            .padding(24)
            .transition(swap)
    }

    /// Hold-type-release search: the query and the best matches. The first runs on release.
    private var search: some View {
        let results = state.results
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                Text(state.query)
                    .fontWeight(.medium)
                    .lineLimit(1)
            }
            .font(state.style.font(14))
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            Divider().padding(.horizontal, 8)
            if results.isEmpty {
                Text("No matches")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
            } else {
                VStack(spacing: 2) {
                    ForEach(Array(results.enumerated()), id: \.element.id) { index, result in
                        ResultRow(result: result, isSelected: index == state.selectedIndex)
                    }
                }
                .padding(8)
                if results.count > 1 {
                    Text("↑↓ to choose · release to open")
                        .font(state.style.font(11))
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 8)
                }
            }
        }
        .frame(width: state.style.width(360), alignment: .leading)
        .panelSurface(in: .rect(cornerRadius: 20))
        .shadow(color: .black.opacity(0.15), radius: 20, y: 8)
        .padding(24)
        .transition(swap)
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
        .frame(width: state.style.width(state.items.count > 8 ? 600 : 340), alignment: .leading)
        .panelSurface(in: .rect(cornerRadius: 20))
        .shadow(color: .black.opacity(0.15), radius: 20, y: 8)
        .padding(24)
        .transition(swap)
    }
}

/// Leader symbol followed by the groups navigated into: ⌘ › Open › Web
private struct Breadcrumbs: View {
    @Environment(\.panelStyle) private var style
    let symbol: String?
    let path: [Node]

    var body: some View {
        HStack(spacing: 6) {
            if let symbol {
                Image(systemName: symbol)
                    .font(style.font(13, weight: .semibold))
                    .frame(width: 26, height: 24)
                    .background(.tint.opacity(0.2), in: .rect(cornerRadius: 6))
                    .foregroundStyle(.tint)
            }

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
        .font(style.font(14))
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
    @Environment(\.panelStyle) private var style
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
                    .font(style.font(11).monospacedDigit())
                    .foregroundStyle(.secondary)
                Image(systemName: "chevron.right")
                    .font(style.font(11, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .font(style.font(13))
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .contentShape(.rect)
    }
}

private struct ResultRow: View {
    @Environment(\.panelStyle) private var style
    let result: SearchResult
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 10) {
            NodeIcon(node: result.node)
                .frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(result.title)
                    .lineLimit(1)
                Text(result.subtitle)
                    .font(style.font(11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            if isSelected {
                Image(systemName: "return")
                    .font(style.font(11, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .font(style.font(13))
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(isSelected ? AnyShapeStyle(.tint.opacity(0.15)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 8))
    }
}

struct KeyCap: View {
    @Environment(\.panelStyle) private var style
    let key: String
    var emphasized = false

    var body: some View {
        Text(key == " " ? "␣" : key)
            .font(style.font(12, weight: .semibold, design: .monospaced))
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
