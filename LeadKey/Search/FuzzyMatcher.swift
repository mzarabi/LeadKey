import Foundation

/// Scores how well a typed query matches a name, for hold-type-release search.
///
/// The query's characters must appear in the text in order (case-insensitive). Matches at the
/// start of the text or of a word, and runs of consecutive characters, score higher; gaps and
/// long names score a little lower. So `mt` and `team` both find "Microsoft Teams".
nonisolated enum FuzzyMatcher {
    static func score(_ query: String, in text: String) -> Int? {
        let q = Array(query.lowercased().filter { !$0.isWhitespace })
        let original = Array(text)
        let t = original.map { Character($0.lowercased()) }
        guard !q.isEmpty, q.count <= t.count else { return nil }

        let bonus = original.indices.map { wordStartBonus(original, at: $0) }

        // best[j]: best score with the current query character matched at text position j.
        var best = [Int?](repeating: nil, count: t.count)
        for j in t.indices where t[j] == q[0] {
            best[j] = 1 + bonus[j] - min(j, 3)
        }
        for i in 1..<q.count {
            var next = [Int?](repeating: nil, count: t.count)
            for j in t.indices where t[j] == q[i] {
                var top: Int?
                for k in 0..<j {
                    guard let previous = best[k] else { continue }
                    let link = k == j - 1 ? 6 : -min(j - k - 1, 3)
                    top = max(top ?? .min, previous + link)
                }
                if let top { next[j] = top + 1 + bonus[j] }
            }
            best = next
        }
        guard let top = best.compactMap({ $0 }).max() else { return nil }
        return top - t.count / 8
    }

    private static func wordStartBonus(_ text: [Character], at index: Int) -> Int {
        if index == 0 { return 10 }
        let previous = text[index - 1], current = text[index]
        if previous == " " || previous == "-" || previous == "_" || previous == "." || previous == "›" { return 8 }
        if previous.isLowercase && current.isUppercase { return 8 }
        return 0
    }
}
