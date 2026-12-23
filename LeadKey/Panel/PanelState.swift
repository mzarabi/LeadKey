import Observation
import SwiftUI

@Observable
final class PanelState {
    let config: ConfigStore

    /// Keys pressed so far. Nodes are looked up from the live config each time, so a reload
    /// while the panel is open never leaves stale data on screen.
    var pathKeys: [String] = []
    var alignment: Alignment = .top
    var rejectCount = 0
    var reduceAnimations = false
    var style = PanelStyle()
    var searchHistoryEnabled = true
    /// Hold-type-release search: what's been typed once it stopped being a path in the tree.
    var query = "" {
        didSet { if query != oldValue { selectedIndex = 0 } }
    }
    /// The highlighted search result, moved with ↑↓ or Tab. It runs on release.
    var selectedIndex = 0

    var isSearching: Bool { !query.isEmpty }
    /// The launcher was opened by holding the leader with nothing typed: just the empty field.
    var launcherOpen = false

    /// Drives the content's appear/disappear transition. The window is ordered in before this
    /// turns on and ordered out after it turns off, so both directions are visible.
    var isShown = false

    enum Mode: Hashable { case pill, launcher }

    var mode: Mode {
        isSearching || launcherOpen ? .launcher : .pill
    }

    var selectedResult: SearchResult? {
        let results = results
        return results.indices.contains(selectedIndex) ? results[selectedIndex] : results.first
    }

    nonisolated static func step(_ index: Int, by delta: Int, count: Int) -> Int {
        guard count > 0 else { return 0 }
        return ((index + delta) % count + count) % count
    }

    /// Best matches for `query`; the first one runs when the leader is released.
    /// Cached, because the views and the key handler read it several times per keystroke.
    var results: [SearchResult] {
        guard isSearching else { return [] }
        let apps = AppCatalog.shared.apps
        let key = ResultsKey(
            query: query,
            configLoaded: config.lastLoaded,
            appCount: apps.count,
            history: searchHistoryEnabled
        )
        if let cached = resultsCache, cached.key == key { return cached.results }
        let results = SearchIndex.results(
            for: query,
            nodes: config.nodes,
            apps: apps,
            limit: 8,
            boosts: searchHistoryEnabled ? SearchHistory.shared.boosts(for: query) : [:]
        )
        resultsCache = (key, results)
        return results
    }

    private struct ResultsKey: Equatable {
        var query: String
        var configLoaded: Date?
        var appCount: Int
        var history: Bool
    }

    func invalidateResults() { resultsCache = nil }

    @ObservationIgnored private var resultsCache: (key: ResultsKey, results: [SearchResult])?

    init(config: ConfigStore) {
        self.config = config
    }

    var path: [Node] {
        var nodes: [Node] = []
        var level = config.nodes
        for key in pathKeys {
            guard let node = level.first(where: { $0.key == key }), node.isGroup else { break }
            nodes.append(node)
            level = node.children
        }
        return nodes
    }

    var items: [Node] {
        path.last?.children ?? config.nodes
    }
}

struct PanelStyle: Equatable {
    var theme = PanelTheme.glass
    var scale: Double = 1
    var design = Font.Design.default
    var accent: Color?

    init() {}

    init(theme: PanelTheme, size: PanelSize, font: PanelFont, accent: PanelAccent) {
        self.theme = theme
        scale = size.scale
        design = switch font {
        case .system: .default
        case .rounded: .rounded
        case .serif: .serif
        case .monospaced: .monospaced
        }
        self.accent = switch accent {
        case .system: nil
        case .blue: .blue
        case .purple: .purple
        case .pink: .pink
        case .red: .red
        case .orange: .orange
        case .yellow: .yellow
        case .green: .green
        case .graphite: .gray
        }
    }

    func font(_ size: CGFloat, weight: Font.Weight = .regular, design override: Font.Design? = nil) -> Font {
        .system(size: size * scale, weight: weight, design: override ?? design)
    }

    func width(_ points: CGFloat) -> CGFloat { points * scale }
}

private struct PanelStyleKey: EnvironmentKey {
    static let defaultValue = PanelStyle()
}

extension EnvironmentValues {
    var panelStyle: PanelStyle {
        get { self[PanelStyleKey.self] }
        set { self[PanelStyleKey.self] = newValue }
    }
}

private struct PanelSurface: ViewModifier {
    @Environment(\.panelStyle) private var style
    @Environment(\.colorScheme) private var scheme
    /// `nil` rounds the ends fully, for the pill.
    let cornerRadius: CGFloat?

    /// How much the clear glass is dimmed behind the text.
    private static let dim = 0.25

    func body(content: Content) -> some View {
        switch style.theme {
        case .glass:
            // Clear Liquid Glass tuned like the system HUDs, as in CmdTabby and Orb.
            content.background {
                GeometryReader { proxy in
                    ClearGlass(
                        cornerRadius: cornerRadius ?? min(proxy.size.width, proxy.size.height) / 2,
                        dim: Self.dim, dark: scheme == .dark)
                }
            }
            .overlay { shape.stroke(.primary.opacity(0.14), lineWidth: 1) }
        case .frosted:
            content.background(.regularMaterial, in: shape).overlay { shape.stroke(.separator, lineWidth: 0.5) }
        case .solid:
            content.background(Color(nsColor: .windowBackgroundColor), in: shape).overlay { shape.stroke(.separator, lineWidth: 0.5) }
        }
    }

    private var shape: AnyShape {
        cornerRadius.map { AnyShape(RoundedRectangle(cornerRadius: $0, style: .continuous)) } ?? AnyShape(Capsule())
    }
}

extension View {
    func panelSurface(cornerRadius: CGFloat? = nil) -> some View { modifier(PanelSurface(cornerRadius: cornerRadius)) }
}
