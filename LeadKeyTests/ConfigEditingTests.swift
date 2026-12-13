import Foundation
import Testing
@testable import LeadKey

struct ConfigWriterTests {
    static let sample: [Node] = [
        Node(key: "t", content: .action(Action(kind: .app, value: "/System/Applications/Utilities/Terminal.app"))),
        Node(key: "o", label: "Open", icon: "folder", content: .group([
            Node(key: "m", content: .action(Action(kind: .app, value: "/System/Applications/Messages.app"))),
            Node(key: "g", label: "GitHub: home", content: .action(Action(kind: .url, value: "https://github.com/?q=a#b"))),
        ])),
        Node(key: "y", label: "echo 'hi' # not a comment", content: .action(Action(kind: .system, value: "mute"))),
        Node(key: "~", content: .action(Action(kind: .folder, value: "~/Repos"))),
        Node(key: "1", label: "true", content: .action(Action(kind: .url, value: "raycast://extensions/x"))),
        Node(key: "e", label: "Empty", content: .group([])),
    ]

    @Test func roundTrips() throws {
        let yaml = try ConfigWriter.yaml(for: Self.sample)
        let parsed = try ConfigParser.parse(yaml)
        #expect(parsed.issues.isEmpty)
        #expect(parsed.nodes == Self.sample)
    }

    @Test func emptyTreeRoundTrips() throws {
        let parsed = try ConfigParser.parse(try ConfigWriter.yaml(for: []))
        #expect(parsed.nodes.isEmpty)
        #expect(parsed.issues.isEmpty)
    }

    @Test func writesReadableFieldOrder() throws {
        let yaml = try ConfigWriter.yaml(for: [Self.sample[1]])
        let body = yaml.components(separatedBy: "\n").filter { !$0.hasPrefix("#") && !$0.isEmpty }
        #expect(body.first == "- key: \"o\"")
        #expect(body[1] == "  label: Open")
        #expect(body[2] == "  icon: folder")
        #expect(body[3] == "  group:")
    }
}

struct TreeEditTests {
    let tree = ConfigWriterTests.sample

    func keys(_ nodes: [Node]) -> [String] { nodes.map(\.key) }

    @Test func addsAtRootAndInGroup() throws {
        let node = Node(key: "z", content: .action(Action(kind: .url, value: "https://z.com")))
        let atRoot = try TreeEdit.upsert(node, replacing: nil, at: [], in: tree)
        #expect(keys(atRoot).last == "z")
        let inGroup = try TreeEdit.upsert(node, replacing: nil, at: ["o"], in: tree)
        #expect(keys(TreeEdit.children(at: ["o"], in: inGroup)!) == ["m", "g", "z"])
    }

    @Test func rejectsDuplicateAndInvalidKeys() {
        let dup = Node(key: "m", content: .action(Action(kind: .url, value: "https://x.com")))
        #expect(throws: TreeEdit.Failure.duplicateKey("m")) { try TreeEdit.upsert(dup, replacing: nil, at: ["o"], in: tree) }
        let bad = Node(key: "ab", content: .action(Action(kind: .url, value: "https://x.com")))
        #expect(throws: TreeEdit.Failure.invalidKey) { try TreeEdit.upsert(bad, replacing: nil, at: [], in: tree) }
    }

    @Test func editsInPlaceAndCanRenameKey() throws {
        var edited = TreeEdit.children(at: ["o"], in: tree)![0]
        edited.key = "s"
        edited.label = "Messages"
        let result = try TreeEdit.upsert(edited, replacing: "m", at: ["o"], in: tree)
        let group = TreeEdit.children(at: ["o"], in: result)!
        #expect(keys(group) == ["s", "g"])
        #expect(group[0].label == "Messages")
    }

    @Test func removes() throws {
        let result = try TreeEdit.remove(at: ["o", "g"], in: tree)
        #expect(keys(TreeEdit.children(at: ["o"], in: result)!) == ["m"])
    }

    @Test func movesIntoGroupAndReorders() throws {
        let moved = try TreeEdit.move(["t"], to: .inside(["o"]), in: tree)
        #expect(!keys(moved).contains("t"))
        #expect(keys(TreeEdit.children(at: ["o"], in: moved)!) == ["m", "g", "t"])

        let reordered = try TreeEdit.move(["y"], to: .before(["t"]), in: tree)
        #expect(keys(reordered).prefix(2) == ["y", "t"])

        let outOfGroup = try TreeEdit.move(["o", "g"], to: .inside([]), in: tree)
        #expect(keys(outOfGroup).last == "g")
    }

    @Test func refusesBadMoves() {
        #expect(throws: TreeEdit.Failure.moveIntoItself) { try TreeEdit.move(["o"], to: .inside(["o"]), in: tree) }
        // An "m" already exists inside "o".
        let clash = tree + [Node(key: "x", content: .group([Node(key: "m", content: .action(Action(kind: .url, value: "https://m.com")))]))]
        #expect(throws: TreeEdit.Failure.duplicateKey("m")) { try TreeEdit.move(["x", "m"], to: .inside(["o"]), in: clash) }
    }
}

struct TreeEditDragTests {
    static let tree: [Node] = [
        Node(key: "t", content: .action(Action(kind: .app, value: "Teams"))),
        Node(key: "s", content: .action(Action(kind: .app, value: "Safari"))),
        Node(key: "o", content: .group([Node(key: "m", content: .action(Action(kind: .app, value: "Mail")))])),
    ]

    @Test func groupsTwoItemsAtTheTargetsKey() throws {
        let result = try TreeEdit.group(["s"], onto: ["t"], in: Self.tree)
        #expect(result.map(\.key) == ["t", "o"])
        #expect(result[0].isGroup)
        #expect(result[0].children.map(\.key) == ["t", "s"])
    }

    @Test func groupingOntoYourOwnDescendantFails() {
        #expect(throws: TreeEdit.Failure.moveIntoItself) {
            try TreeEdit.group(["o"], onto: ["o", "m"], in: Self.tree)
        }
    }

    @Test func rekeysToAFreeKey() throws {
        let result = try TreeEdit.rekey(["s"], to: "x", at: [], in: Self.tree)
        #expect(result.map(\.key) == ["t", "o", "x"])
    }

    @Test func rekeyOntoATakenKeyFails() {
        #expect(throws: TreeEdit.Failure.duplicateKey("t")) {
            try TreeEdit.rekey(["s"], to: "t", at: [], in: Self.tree)
        }
    }
}

struct TreeEditLiftTests {
    @Test func lastItemReplacesItsGroupOnTheGroupsKey() throws {
        let tree = [
            Node(key: "t", label: "Tools", content: .group([Node(key: "s", content: .action(Action(kind: .app, value: "Safari")))])),
            Node(key: "m", content: .action(Action(kind: .app, value: "Mail"))),
        ]
        let result = try TreeEdit.move(["t", "s"], to: .inside([]), in: tree)
        #expect(result.map(\.key) == ["t", "m"])
        #expect(result[0].action?.value == "Safari")
    }

    @Test func oneOfSeveralKeepsItsOwnKey() throws {
        let tree = [Node(key: "t", content: .group([
            Node(key: "s", content: .action(Action(kind: .app, value: "Safari"))),
            Node(key: "c", content: .action(Action(kind: .app, value: "Chrome"))),
        ]))]
        let result = try TreeEdit.move(["t", "s"], to: .inside([]), in: tree)
        #expect(result.map(\.key) == ["t", "s"])
        #expect(result[0].children.map(\.key) == ["c"])
    }
}
