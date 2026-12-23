import SwiftUI

struct PanelView: View {
    let state: PanelState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: state.alignment) {
            if state.isShown {
                Group {
                    switch state.mode {
                    case .launcher: launcher
                    // Only once you're inside a group: the top level shows nothing.
                    case .pill: if !state.path.isEmpty { pill }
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
        // The launcher just appears, like a launcher should.
        guard !reduceMotion, !state.reduceAnimations, state.mode == .pill else { return .opacity }
        let anchor = state.alignment.unitPoint
        let slide: CGFloat = state.alignment.vertical == .top ? -8 : 8
        return .asymmetric(
            insertion: .opacity
                .combined(with: .scale(scale: 0.94, anchor: anchor))
                .combined(with: .offset(y: slide)),
            removal: .opacity.combined(with: .scale(scale: 0.97, anchor: anchor))
        )
    }

    private var swap: AnyTransition {
        reduceMotion || state.reduceAnimations || state.mode == .launcher ? .opacity : .opacity.combined(with: .scale(scale: 0.96, anchor: state.alignment.unitPoint))
    }

    private var pill: some View {
        Breadcrumbs(path: state.path)
            .padding(.horizontal, 18)
            .padding(.vertical, 9)
            .panelSurface()
            .shadow(color: .black.opacity(0.25), radius: 18, y: 8)
            .shadow(color: .black.opacity(0.18), radius: 1.5, y: 1)
            .padding(24)
            .transition(swap)
    }

    /// Raycast-style: a wide, tall input on its own, and results that drop in below it only
    /// once you've typed something.
    private var launcher: some View {
        let results = state.results
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                if state.query.isEmpty {
                    Text("Search apps and actions…")
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                } else {
                    Text(state.query)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .font(state.style.font(25))
            .padding(.horizontal, 20)
            .frame(height: 70 * state.style.scale)
            if !state.query.isEmpty {
                Divider()
                if results.isEmpty {
                    Text("No matches")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 22)
                } else {
                    VStack(spacing: 2) {
                        ForEach(Array(results.enumerated()), id: \.element.id) { index, result in
                            ResultRow(result: result, isSelected: index == state.selectedIndex)
                        }
                    }
                    .padding(8)
                }
            }
        }
        .frame(width: state.style.width(720), alignment: .leading)
        .panelSurface(cornerRadius: 24)
        .shadow(color: .black.opacity(0.3), radius: 32, y: 14)
        .shadow(color: .black.opacity(0.2), radius: 2, y: 1)
        .padding(24)
        .transition(swap)
    }
}

private struct Breadcrumbs: View {
    @Environment(\.panelStyle) private var style
    let path: [Node]

    var body: some View {
        HStack(spacing: 6) {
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
        .font(style.font(16))
        .lineLimit(1)
    }
}

private struct ResultRow: View {
    @Environment(\.panelStyle) private var style
    let result: SearchResult
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 10) {
            NodeIcon(node: result.node)
                .frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text(result.title)
                    .font(style.font(16))
                    .lineLimit(1)
                Text(result.subtitle)
                    .font(style.font(12))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            if isSelected {
                Image(systemName: "return")
                    .font(style.font(13, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .font(style.font(14))
        .padding(.horizontal, 13)
        .padding(.vertical, 8)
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
