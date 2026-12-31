import Foundation
import Testing
@testable import LeadKey

struct FuzzyMatcherTests {
    @Test(arguments: ["team", "teams", "mt", "ms teams", "MICRO"])
    func findsMicrosoftTeams(query: String) {
        #expect(FuzzyMatcher.score(query, in: "Microsoft Teams") != nil)
    }

    @Test(arguments: ["xyz", "teamz", "smt"])
    func rejectsOutOfOrderOrMissing(query: String) {
        #expect(FuzzyMatcher.score(query, in: "Microsoft Teams") == nil)
    }

    @Test func prefixBeatsMiddle() throws {
        let prefix = try #require(FuzzyMatcher.score("te", in: "Terminal"))
        let middle = try #require(FuzzyMatcher.score("te", in: "Microsoft Teams"))
        #expect(prefix > middle)
    }

    @Test func wordStartsBeatScatteredLetters() throws {
        let words = try #require(FuzzyMatcher.score("vsc", in: "Visual Studio Code"))
        let scattered = try #require(FuzzyMatcher.score("vsc", in: "Viscosity"))
        #expect(words > scattered)
    }

    @Test func emptyQueryMatchesNothing() {
        #expect(FuzzyMatcher.score("", in: "Safari") == nil)
    }
}

@MainActor
struct SearchIndexTests {
    let nodes: [Node] = [
        Node(key: "t", label: nil, content: .action(Action(kind: .app, value: "/Applications/Terminal.app"))),
        Node(key: "o", label: "Open", content: .group([
            Node(key: "g", label: "GitHub", content: .action(Action(kind: .url, value: "https://github.com"))),
        ])),
    ]
    let apps = [
        AppEntry(path: "/Applications/Terminal.app", name: "Terminal"),
        AppEntry(path: "/Applications/Microsoft Teams.app", name: "Microsoft Teams"),
    ]

    func search(_ query: String, limit: Int = 6) -> [SearchResult] {
        SearchIndex.results(for: query, nodes: nodes, apps: apps, limit: limit, appPath: { $0 })
    }

    @Test func findsInstalledAppsNotInConfig() {
        #expect(search("team").first?.title == "Microsoft Teams")
    }

    @Test func configAppAppearsOnce() {
        let results = search("terminal")
        #expect(results.count == 1)
        #expect(results.first?.isFromConfig == true)
    }

    @Test func findsURLByLabelAndShowsPath() {
        let result = search("github").first
        #expect(result?.action?.kind == .url)
        #expect(result?.subtitle == "Open")
    }

    @Test func resultsCarryTheirKeys() {
        #expect(search("github").first?.keys.count == 2)
        #expect(search("team").first?.keys == [])
    }

    @Test func findsSettingsPages() {
        let panes = SettingsPanes.scan()
        let results = SearchIndex.results(for: "bluetooth", nodes: nodes, apps: apps, panes: panes, appPath: { $0 })
        #expect(results.first?.subtitle == "System Settings")
        #expect(results.first?.action?.value == "x-apple.systempreferences:com.apple.BluetoothSettings")
    }

    @Test func respectsLimit() {
        #expect(search("e", limit: 1).count == 1)
    }

    @Test func blankQueryHasNoResults() {
        #expect(search("  ").isEmpty)
    }
}

@MainActor
struct SearchEnabledTests {
    @Test func defaultsToOffAndPersists() throws {
        let suite = "LeadKeyTests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        #expect(!preferences.searchEnabled)
        preferences.searchEnabled = true
        #expect(Preferences(defaults: defaults).searchEnabled)
    }
}

struct HoldResolutionTests {
    let terminal = Node(key: "t", label: "Terminal", content: .action(Action(kind: .app, value: "Terminal")))
    let slack = Node(key: "s", label: "Slack", content: .action(Action(kind: .app, value: "Slack")))
    var nodes: [Node] {
        [terminal, Node(key: "o", label: "Open", content: .group([slack]))]
    }

    @Test func nothingTyped() {
        #expect(HoldResolution.resolve([], nodes: nodes) == .empty)
    }

    @Test func singleBoundKeyIsTheAction() {
        #expect(HoldResolution.resolve(["t"], nodes: nodes) == .action(terminal, path: ["t"]))
    }

    @Test func groupKeyIsAGroup() {
        #expect(HoldResolution.resolve(["o"], nodes: nodes) == .group(["o"]))
    }

    @Test func pathIntoGroupIsTheAction() {
        #expect(HoldResolution.resolve(["o", "s"], nodes: nodes) == .action(slack, path: ["o", "s"]))
    }

    @Test func keysAfterAnActionAreASearch() {
        #expect(HoldResolution.resolve(["t", "e", "a", "m"], nodes: nodes) == .search("team"))
    }

    @Test func unknownKeyInGroupIsASearch() {
        #expect(HoldResolution.resolve(["o", "x"], nodes: nodes) == .search("ox"))
    }

    @Test func unboundFirstKeyIsASearch() {
        #expect(HoldResolution.resolve(["z"], nodes: nodes) == .search("z"))
    }
}

@MainActor
struct SearchDelayTests {
    func freshDefaults() -> UserDefaults {
        let name = "SearchDelayTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func defaultsToPointEight() {
        #expect(Preferences(defaults: freshDefaults()).searchDelay == 0.8)
    }

    @Test func persists() {
        let defaults = freshDefaults()
        Preferences(defaults: defaults).searchDelay = 0
        #expect(Preferences(defaults: defaults).searchDelay == 0)
    }
}

@MainActor
struct LauncherPreferencesTests {
    func freshDefaults() -> UserDefaults {
        let name = "LauncherPreferencesTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func minLettersDefaultsToTwoAndIsClamped() {
        let defaults = freshDefaults()
        let preferences = Preferences(defaults: defaults)
        #expect(preferences.launcherMinLetters == 2)
        preferences.launcherMinLetters = 9
        #expect(preferences.launcherMinLetters == Preferences.launcherLettersRange.upperBound)
        #expect(Preferences(defaults: defaults).launcherMinLetters == Preferences.launcherLettersRange.upperBound)
    }
}

struct SelectionStepTests {
    @Test func movesDown() { #expect(PanelState.step(0, by: 1, count: 3) == 1) }
    @Test func wrapsPastTheEnd() { #expect(PanelState.step(2, by: 1, count: 3) == 0) }
    @Test func wrapsBeforeTheStart() { #expect(PanelState.step(0, by: -1, count: 3) == 2) }
    @Test func emptyListStaysAtZero() { #expect(PanelState.step(0, by: 1, count: 0) == 0) }
}

@MainActor
struct SearchHistoryTests {
    func freshDefaults() -> UserDefaults {
        let name = "SearchHistoryTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func recordsEveryPrefix() {
        let history = SearchHistory(defaults: freshDefaults())
        history.record(query: "Team", itemKey: "teams")
        #expect(history.boosts(for: "te") == ["teams": 4])
        #expect(history.boosts(for: "TEAM") == ["teams": 4])
        #expect(history.boosts(for: "teams").isEmpty)
    }

    @Test func picksAreCapped() {
        let history = SearchHistory(defaults: freshDefaults())
        for _ in 0..<10 { history.record(query: "te", itemKey: "teams") }
        #expect(history.boosts(for: "te") == ["teams": SearchHistory.maxPicks * SearchHistory.pointsPerPick])
    }

    @Test func suggestsOftenSearchedAppsForTheLetterFirst() {
        let history = SearchHistory(defaults: freshDefaults())
        history.record(query: "jo", itemKey: "app:/Applications/Journal.app")
        let apps = ["JetBrains Toolbox", "Journal", "Jumper", "Mail"].map {
            AppEntry(path: "/Applications/\($0).app", name: $0)
        }
        let names = AppSuggestions.order(
            for: "j", apps: apps, running: [apps[3], apps[0]],
            assigned: ["/Applications/Jumper.app"], picks: history.totals()
        ).map(\.name)
        #expect(names == ["Journal", "JetBrains Toolbox", "Mail"])
    }

    @Test func pickingSomethingElseLowersTheOthers() {
        let history = SearchHistory(defaults: freshDefaults())
        history.record(query: "te", itemKey: "teams")
        history.record(query: "te", itemKey: "teams")
        history.record(query: "te", itemKey: "terminal")
        #expect(history.boosts(for: "te") == ["teams": 4, "terminal": 4])
        history.record(query: "te", itemKey: "terminal")
        #expect(history.boosts(for: "te") == ["terminal": 8])
    }

    @Test func clearForgetsEverything() {
        let history = SearchHistory(defaults: freshDefaults())
        history.record(query: "te", itemKey: "teams")
        history.clear()
        #expect(history.boosts(for: "te").isEmpty)
    }

    @Test func persists() {
        let defaults = freshDefaults()
        SearchHistory(defaults: defaults).record(query: "te", itemKey: "teams")
        #expect(SearchHistory(defaults: defaults).boosts(for: "te") == ["teams": 4])
    }
}

@MainActor
struct SearchRankingTests {
    let nodes: [Node] = [
        Node(key: "t", label: nil, content: .action(Action(kind: .app, value: "/Applications/Terminal.app"))),
    ]
    let apps = [AppEntry(path: "/Applications/Microsoft Teams.app", name: "Microsoft Teams")]
    let teamsKey = "app:/Applications/Microsoft Teams.app"

    func search(_ query: String, boosts: [String: Int] = [:]) -> [SearchResult] {
        SearchIndex.results(for: query, nodes: nodes, apps: apps, appPath: { $0 }, boosts: boosts)
    }

    @Test func bestMatchWinsWithoutHistory() {
        #expect(search("te").first?.title == "Terminal")
    }

    @Test func historyLiftsTheUsualPick() {
        #expect(search("te", boosts: [teamsKey: 8]).first?.title == "Microsoft Teams")
    }

    @Test func historyNeverAddsNonMatches() {
        #expect(search("xyz", boosts: [teamsKey: 20]).isEmpty)
    }

    @Test func configAppsUseTheirResolvedPathAsKey() {
        #expect(search("term").first?.itemKey == "app:/Applications/Terminal.app")
    }
}
