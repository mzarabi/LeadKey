import SwiftUI
import Testing
@testable import LeadKey

@MainActor
struct SettingsSearchTests {
    private func height(query: String) -> CGFloat {
        let view = SettingsSection(title: "Look") {
            SettingsRow(.theme) { Text("a") }
            SettingsRow(.opacity) { Text("b") }.settingsEnabled(false)
        }
        .environment(\.settingsQuery, query)
        .frame(width: 400)
        let renderer = ImageRenderer(content: view)
        return renderer.nsImage?.size.height ?? 0
    }

    @Test func noQueryShowsEveryRow() {
        #expect(height(query: "") > height(query: "theme"))
    }

    @Test func rowsThatDontMatchAreHidden() {
        #expect(height(query: "theme") > 0)
        #expect(height(query: "theme") < height(query: ""))
    }

    @Test func rowsWrappedInModifiersStillMatch() {
        #expect(height(query: "see-through") == height(query: "theme"))
        #expect(height(query: "see-through") > 0)
    }

    @Test func aSectionWithNoMatchDisappears() {
        #expect(height(query: "zzzz") == 0)
    }

    @Test func aMatchingSectionTitleShowsAllRows() {
        #expect(height(query: "look") == height(query: ""))
    }

    @Test func pageMatchesRowWords() {
        #expect(SettingsTab.appearance.matches("see-through"))
        #expect(SettingsTab.leaderKey.matches("microsoft teams"))
        #expect(!SettingsTab.general.matches("see-through"))
        #expect(SettingsTab.keys.matches("yaml"))
    }

    @Test func wordsMatchFromTheirStart() {
        #expect(SettingsItem.font.matches("font"))
        #expect(!SettingsItem.font.matches("space"))
        #expect(SettingsItem.instantSpaces.matches("space"))
        #expect(SettingsItem.instantSpaces.matches("spaces instant"))
        #expect(!SettingsTab.appearance.matches("space"))
        #expect(SettingsTab.leaderKey.matches("space"))
    }

    @Test func everyListedItemBelongsToTheListOnce() {
        #expect(Set(SettingsItem.all).count == SettingsItem.all.count)
    }
}
