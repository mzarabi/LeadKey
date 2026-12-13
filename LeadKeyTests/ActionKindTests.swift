import Foundation
import Testing
@testable import LeadKey

struct SystemActionParserTests {
    @Test func parsesSystemAction() throws {
        let result = try ConfigParser.parse("- { key: l, system: lock }")
        #expect(result.issues.isEmpty)
        #expect(result.nodes.first?.action == Action(kind: .system, value: "lock"))
    }

    @Test func rejectsUnknownSystemAction() throws {
        let result = try ConfigParser.parse("- { key: l, system: explode }")
        #expect(result.nodes.isEmpty)
        #expect(result.issues.count == 1)
    }
}

struct ShortcutParserTests {
    @Test func parsesShortcut() throws {
        let result = try ConfigParser.parse("- { key: h, shortcut: Morning routine }")
        #expect(result.issues.isEmpty)
        #expect(result.nodes.first?.action == Action(kind: .shortcut, value: "Morning routine"))
        #expect(result.nodes.first?.displayLabel == "Morning routine")
    }
}

struct ShortcutCatalogTests {
    @Test func parsesListOutput() {
        let output = "Toggle Do Not Disturb\n\n  Brightness  \nAction Menu\nBrightness\n"
        #expect(ShortcutCatalog.parse(output) == ["Action Menu", "Brightness", "Toggle Do Not Disturb"])
    }
}
