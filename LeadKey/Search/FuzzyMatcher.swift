import Foundation

/// Scores how well a typed query matches a name, for search.
///
/// The query's characters must appear in the text in order (case-insensitive). Matches at the
/// start of the text or of a word, and runs of consecutive characters, score higher; gaps and
/// long names score a little lower. So `mt` and `team` both find "Microsoft Teams".
///
/// How strictly the characters must line up depends on `matching`:
/// - `.loose`: anywhere in order, with gaps.
/// - `.balanced`: each run of consecutive characters must start at the start of a word.
/// - `.strict`: the query must appear as one run.
nonisolated enum FuzzyMatcher {
    static func score(_ query: String, in text: String, matching: SearchMatching = .loose) -> Int? {
        let q = Array(query.lowercased().filter { !$0.isWhitespace })
        let original = Array(text)
        let t = original.map(fold)
        guard !q.isEmpty, q.count <= t.count else { return nil }

        var next = q.startIndex
        for ch in t where ch == q[next] {
            next += 1
            if next == q.endIndex { break }
        }
        guard next == q.endIndex else { return nil }

        let bonus = original.indices.map { wordStartBonus(original, at: $0) }

        // best[j]: best score with the current query character matched at text position j.
        var best = [Int?](repeating: nil, count: t.count)
        for j in t.indices where t[j] == q[0] && (matching != .balanced || bonus[j] > 0) {
            best[j] = 1 + bonus[j] - min(j, 3)
        }
        for i in 1..<q.count {
            var next = [Int?](repeating: nil, count: t.count)
            // farthest[m]: best score among best[0...m], for matches 4+ positions back.
            var farthest = [Int?](repeating: nil, count: t.count)
            var running: Int?
            for m in t.indices {
                if let value = best[m] { running = max(running ?? .min, value) }
                farthest[m] = running
            }
            for j in t.indices where t[j] == q[i] {
                var top: Int?
                if j > 0, let adjacent = best[j - 1] { top = adjacent + 6 }
                // Non-adjacent: a new run, which balanced allows only at a word start and strict never.
                // The gap penalty caps at 3, so anything 4+ back costs the same.
                if matching == .loose || (matching == .balanced && bonus[j] > 0) {
                    for k in max(0, j - 4)..<max(0, j - 1) {
                        guard let previous = best[k] else { continue }
                        top = max(top ?? .min, previous - min(j - k - 1, 3))
                    }
                    if j >= 5, let farBest = farthest[j - 5] {
                        top = max(top ?? .min, farBest - 3)
                    }
                }
                if let top { next[j] = top + 1 + bonus[j] }
            }
            best = next
        }
        guard let top = best.compactMap({ $0 }).max() else { return nil }
        return top - t.count / 8
    }

    /// Lowercases one character, without allocating a `String` for plain ASCII.
    private static func fold(_ ch: Character) -> Character {
        if let ascii = ch.asciiValue {
            return (65...90).contains(ascii) ? Character(Unicode.Scalar(ascii + 32)) : ch
        }
        return ch.lowercased().first ?? ch
    }

    private static func wordStartBonus(_ text: [Character], at index: Int) -> Int {
        if index == 0 { return 10 }
        let previous = text[index - 1], current = text[index]
        if previous == " " || previous == "-" || previous == "_" || previous == "." || previous == "›" { return 8 }
        if previous.isLowercase && current.isUppercase { return 8 }
        return 0
    }
}
