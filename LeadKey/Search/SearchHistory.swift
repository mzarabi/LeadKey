import Foundation

/// Remembers which search result you run for what you typed, so search ranks it higher next time.
///
/// A pick is recorded under every prefix of the query, so choosing Teams with `team` also
/// nudges `te`. Each pick is worth +4 (up to +20); picking something else for the same prefix
/// takes 1 off the others, so a changed habit wins out.
@MainActor
final class SearchHistory {
    static let shared = SearchHistory()

    static let pointsPerPick = 4
    static let maxPicks = 5
    static let maxQueries = 500

    private let defaults: UserDefaults
    private var picks: [String: [String: Int]]
    private var order: [String]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let stored = defaults.dictionary(forKey: Keys.picks) as? [String: [String: Int]] ?? [:]
        picks = stored
        order = defaults.stringArray(forKey: Keys.order)?.filter { stored[$0] != nil } ?? []
    }

    func record(query: String, itemKey: String) {
        let text = Self.normalize(query)
        guard !text.isEmpty else { return }

        for length in 1...text.count {
            let prefix = String(text.prefix(length))
            var counts = picks[prefix] ?? [:]
            for key in counts.keys where key != itemKey {
                counts[key] = counts[key].map { $0 - 1 }.flatMap { $0 > 0 ? $0 : nil }
            }
            counts[itemKey] = min((counts[itemKey] ?? 0) + 1, Self.maxPicks)
            picks[prefix] = counts
            order.removeAll { $0 == prefix }
            order.append(prefix)
        }

        while order.count > Self.maxQueries {
            picks[order.removeFirst()] = nil
        }
        save()
    }

    func boosts(for query: String) -> [String: Int] {
        (picks[Self.normalize(query)] ?? [:]).mapValues { $0 * Self.pointsPerPick }
    }

    /// How often each result was run, over everything typed. A pick counts once per prefix of
    /// what was typed, so this ranks results against each other rather than counting launches.
    func totals() -> [String: Int] {
        picks.values.reduce(into: [:]) { totals, counts in totals.merge(counts, uniquingKeysWith: +) }
    }

    func clear() {
        picks = [:]
        order = []
        save()
    }

    private func save() {
        defaults.set(picks, forKey: Keys.picks)
        defaults.set(order, forKey: Keys.order)
    }

    nonisolated static func normalize(_ query: String) -> String {
        query.lowercased().filter { !$0.isWhitespace }
    }

    private enum Keys {
        static let picks = "searchHistory"
        static let order = "searchHistoryOrder"
    }
}
