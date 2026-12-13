import Foundation
import Testing
@testable import LeadKey

struct ConfigParserTests {
    @Test func parsesNestedTree() throws {
        let yaml = """
        - key: t
          app: /Applications/Ghostty.app
        - key: o
          label: Open
          group:
            - { key: m, app: /System/Applications/Messages.app }
            - { key: g, url: https://github.com, label: GitHub }
        - key: s
          system: mute
          icon: speaker
        - key: r
          folder: ~/Repos
        """
        let result = try ConfigParser.parse(yaml)
        #expect(result.issues.isEmpty)
        #expect(result.nodes.map(\.key) == ["t", "o", "s", "r"])

        let open = result.nodes[1]
        #expect(open.isGroup)
        #expect(open.displayLabel == "Open")
        #expect(open.children.map(\.key) == ["m", "g"])
        #expect(open.children[0].action == Action(kind: .app, value: "/System/Applications/Messages.app"))
        #expect(result.nodes[2].icon == "speaker")
    }

    @Test func derivesLabels() throws {
        let yaml = """
        - { key: a, app: /Applications/Ghostty.app }
        - { key: u, url: "https://github.com/foo" }
        - { key: f, folder: ~/Downloads }
        - { key: c, system: dark-mode }
        """
        let labels = try ConfigParser.parse(yaml).nodes.map(\.displayLabel)
        #expect(labels == ["Ghostty", "github.com", "Downloads", "Toggle dark mode"])
    }

    @Test func reportsDuplicateKeysAndKeepsFirst() throws {
        let yaml = """
        - key: g
          label: Outer
          group:
            - { key: a, url: https://a.com }
            - { key: a, url: https://b.com }
        """
        let result = try ConfigParser.parse(yaml)
        #expect(result.issues.count == 1)
        #expect(result.issues[0].path == ["g", "a"])
        #expect(result.nodes[0].children.count == 1)
        #expect(result.nodes[0].children[0].action?.value == "https://a.com")
    }

    @Test func reportsMissingOrMultipleTypes() throws {
        let yaml = """
        - { key: a }
        - { key: b, app: /A.app, url: https://x.com }
        - { key: c, url: https://ok.com }
        """
        let result = try ConfigParser.parse(yaml)
        #expect(result.nodes.map(\.key) == ["c"])
        #expect(result.issues.map(\.path) == [["a"], ["b"]])
    }

    @Test func reportsBadKeys() throws {
        let yaml = """
        - { url: https://nokey.com }
        - { key: ab, url: https://long.com }
        """
        let result = try ConfigParser.parse(yaml)
        #expect(result.nodes.isEmpty)
        #expect(result.issues.map(\.path) == [["#1"], ["ab"]])
    }

    @Test func emptyFileIsEmptyTree() throws {
        let result = try ConfigParser.parse("  \n# just a comment\n")
        #expect(result.nodes.isEmpty)
        #expect(result.issues.isEmpty)
    }

    @Test func rejectsNonListRoot() {
        #expect(throws: ConfigParser.ParseError.self) {
            try ConfigParser.parse("key: a\napp: /A.app")
        }
    }

    @Test func rejectsMalformedYAML() {
        #expect(throws: ConfigParser.ParseError.self) {
            try ConfigParser.parse("- key: [unclosed")
        }
    }

    @Test func bundledDefaultConfigIsValid() throws {
        let url = try #require(Bundle.main.url(forResource: "DefaultConfig", withExtension: "yaml"))
        let result = try ConfigParser.parse(String(contentsOf: url, encoding: .utf8))
        #expect(result.issues.isEmpty)
        #expect(!result.nodes.isEmpty)
    }
}
