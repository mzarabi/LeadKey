import AppKit
import Testing
@testable import LeadKey

@MainActor
struct HoldSequenceTests {
    @Test func startsEmpty() {
        let sequence = HoldSequence()
        #expect(sequence.isEmpty)
        #expect(sequence.lastModifiers.isEmpty)
    }

    @Test func removingAKeyDropsItsModifiers() {
        var sequence = HoldSequence()
        sequence.append("o", modifiers: [])
        sequence.append("g", modifiers: .control)
        #expect(sequence.keys == ["o", "g"])
        #expect(sequence.lastModifiers == .control)
        sequence.removeLast()
        #expect(sequence.keys == ["o"])
        #expect(sequence.lastModifiers.isEmpty)
    }

    @Test func addingDoesNotChangeTheSequence() {
        var sequence = HoldSequence()
        sequence.append("t", modifiers: [])
        #expect(sequence.adding("e") == ["t", "e"])
        #expect(sequence.keys == ["t"])
    }

    @Test func clearForgetsEverything() {
        var sequence = HoldSequence()
        sequence.append("t", modifiers: .option)
        sequence.clear()
        #expect(sequence.isEmpty)
        #expect(sequence.lastModifiers.isEmpty)
    }
}
