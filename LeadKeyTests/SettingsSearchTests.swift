import SwiftUI
import Testing
@testable import LeadKey

@MainActor
struct SettingsSearchTests {
    private func height(query: String) -> CGFloat {
        let view = SettingsSection(title: "History") {
            SettingsRow(.searchHistory) { Text("a") }
            SettingsRow(.forgetHistory) { Text("b") }.settingsEnabled(false)
        }
        .environment(\.settingsQuery, query)
        .frame(width: 400)
        let renderer = ImageRenderer(content: view)
        return renderer.nsImage?.size.height ?? 0
    }

    @Test func noQueryShowsEveryRow() {
        #expect(height(query: "") > height(query: "remember"))
    }

    @Test func rowsThatDontMatchAreHidden() {
        #expect(height(query: "remember") > 0)
        #expect(height(query: "remember") < height(query: ""))
    }

    @Test func rowsWrappedInModifiersStillMatch() {
        #expect(height(query: "forget") > 0)
        #expect(height(query: "forget") < height(query: ""))
    }

    @Test func aSectionWithNoMatchDisappears() {
        #expect(height(query: "zzzz") == 0)
    }

    @Test func aMatchingSectionTitleShowsAllRows() {
        #expect(height(query: "history") == height(query: ""))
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
        #expect(SettingsTab.general.matches("space"))
    }

    @Test func everyListedItemBelongsToTheListOnce() {
        #expect(Set(SettingsItem.all).count == SettingsItem.all.count)
    }
}
