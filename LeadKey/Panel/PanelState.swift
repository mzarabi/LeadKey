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
    let style = PanelStyle()
    var searchHistoryEnabled = true
    var searchMatching = SearchMatching.balanced
    /// What's been typed in search.
    var query = "" {
        didSet { if query != oldValue { selectedIndex = 0 } }
    }
    /// The highlighted search result, moved with ↑↓ or Tab. Return runs it.
    var selectedIndex = 0

    var isSearching: Bool { !query.isEmpty }
    /// Search is open, even with nothing typed yet: just the empty field.
    var searchOpen = false

    /// Drives the content's appear/disappear transition. The window is ordered in before this
    /// turns on and ordered out after it turns off, so both directions are visible.
    var isShown = false

    enum Mode: Hashable { case pill, search }

    var mode: Mode {
        isSearching || searchOpen ? .search : .pill
    }

    /// Shown in place of results when the query is a sum or a unit conversion.
    var answer: QuickAnswer? { QuickAnswer(query) }
    /// Whether Return can copy the answer: only when search has keyboard input of its own.
    var canCopy = false

    var selectedResult: SearchResult? {
        let results = results
        return results.indices.contains(selectedIndex) ? results[selectedIndex] : results.first
    }

    nonisolated static func step(_ index: Int, by delta: Int, count: Int) -> Int {
        guard count > 0 else { return 0 }
        return ((index + delta) % count + count) % count
    }

    /// Best matches for `query`; Return runs the highlighted one.
    /// Cached, because the views and the key handler read it several times per keystroke.
    var results: [SearchResult] {
        guard isSearching, answer == nil else { return [] }
        let apps = AppCatalog.shared.apps
        let key = ResultsKey(
            query: query,
            configLoaded: config.lastLoaded,
            appCount: apps.count,
            paneCount: AppCatalog.shared.panes.count,
            history: searchHistoryEnabled,
            matching: searchMatching
        )
        if let cached = resultsCache, cached.key == key { return cached.results }
        let results = SearchIndex.results(
            for: query,
            nodes: config.nodes,
            apps: apps,
            panes: AppCatalog.shared.panes,
            limit: 8,
            boosts: searchHistoryEnabled ? SearchHistory.shared.boosts(for: query) : [:],
            matching: searchMatching
        )
        resultsCache = (key, results)
        return results
    }

    private struct ResultsKey: Equatable {
        var query: String
        var configLoaded: Date?
        var appCount: Int
        var paneCount: Int
        var history: Bool
        var matching: SearchMatching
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

/// The panel's text size and width, a little under the system default.
struct PanelStyle: Equatable {
    let scale: Double = 0.95

    func font(_ size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> Font {
        .system(size: size * scale, weight: weight, design: design)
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

/// Clear Liquid Glass tuned like the system HUDs, as in CmdTabby and Orb, with a thin outline.
private struct PanelSurface: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    /// `nil` rounds the ends fully, for the pill.
    let cornerRadius: CGFloat?

    /// How much the clear glass is dimmed behind the text.
    private static let dim = 0.25

    func body(content: Content) -> some View {
        content
            .background {
                GeometryReader { proxy in
                    ClearGlass(
                        cornerRadius: cornerRadius ?? min(proxy.size.width, proxy.size.height) / 2,
                        dim: Self.dim, dark: scheme == .dark)
                }
            }
            .overlay { shape.stroke(.primary.opacity(0.14), lineWidth: 1) }
    }

    private var shape: AnyShape {
        cornerRadius.map { AnyShape(RoundedRectangle(cornerRadius: $0, style: .continuous)) } ?? AnyShape(Capsule())
    }
}

extension View {
    func panelSurface(cornerRadius: CGFloat? = nil) -> some View { modifier(PanelSurface(cornerRadius: cornerRadius)) }
}
