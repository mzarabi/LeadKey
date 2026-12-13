import Testing
@testable import LeadKey

@MainActor
struct KeyboardMapTests {
    @Test func mapCoversLettersAndDigits() {
        // Follows the current layout, so only its shape is fixed: four rows, at least 36 distinct keys.
        #expect(KeyboardMapView.rows.count == 4)
        #expect(KeyboardMapView.allKeys.count >= 36)
    }

    @Test func kindFollowsContent() {
        let app = Node(key: "t", content: .action(Action(kind: .app, value: "Teams")))
        let url = Node(key: "g", content: .action(Action(kind: .url, value: "https://github.com")))
        let group = Node(key: "o", content: .group([app]))
        #expect(NodeKind(app) == .app)
        #expect(NodeKind(url) == .link)
        #expect(NodeKind(group) == .group)
    }

    @Test func levelLookupFindsNestedGroup() {
        let inner = Node(key: "t", content: .action(Action(kind: .app, value: "Teams")))
        let tree = [Node(key: "o", content: .group([inner]))]
        #expect(TreeEdit.children(at: ["o"], in: tree)?.map(\.key) == ["t"])
        #expect(TreeEdit.children(at: ["x"], in: tree) == nil)
    }
}
