import SwiftUI
import Testing
@testable import LeadKey

@MainActor
struct SettingsSearchTests {
    private func height(query: String) -> CGFloat {
        let view = SettingsSection(title: "Hold mode") {
            SettingsRow(.launcherOnHold) { Text("a") }
            SettingsRow(.launcherOnTyping) { Text("b") }.settingsEnabled(false)
        }
        .environment(\.settingsQuery, query)
        .frame(width: 400)
        let renderer = ImageRenderer(content: view)
        return renderer.nsImage?.size.height ?? 0
    }

    @Test func noQueryShowsEveryRow() {
        #expect(height(query: "") > height(query: "holding"))
    }

    @Test func rowsThatDontMatchAreHidden() {
        #expect(height(query: "holding") > 0)
        #expect(height(query: "holding") < height(query: ""))
    }

    @Test func rowsWrappedInModifiersStillMatch() {
        #expect(height(query: "typing") > 0)
        #expect(height(query: "typing") < height(query: ""))
    }

    @Test func aSectionWithNoMatchDisappears() {
        #expect(height(query: "zzzz") == 0)
    }

    @Test func aMatchingSectionTitleShowsAllRows() {
        #expect(height(query: "hold mode") == height(query: ""))
    }

    @Test func pageMatchesRowWords() {
        #expect(SettingsTab.launcher.matches("microsoft teams"))
        #expect(!SettingsTab.general.matches("microsoft teams"))
        #expect(SettingsTab.keys.matches("yaml"))
    }

    @Test func wordsMatchFromTheirStart() {
        #expect(SettingsItem.searchHistory.matches("history"))
        #expect(!SettingsItem.searchHistory.matches("space"))
        #expect(SettingsItem.instantSpaces.matches("space"))
        #expect(SettingsItem.instantSpaces.matches("spaces instant"))
        #expect(!SettingsTab.launcher.matches("space"))
        #expect(SettingsTab.leaderKey.matches("space"))
    }

    @Test func everyListedItemBelongsToTheListOnce() {
        #expect(Set(SettingsItem.all).count == SettingsItem.all.count)
    }
}
