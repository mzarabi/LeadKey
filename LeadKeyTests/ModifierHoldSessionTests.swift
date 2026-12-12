import Testing
@testable import LeadKey

struct ModifierHoldSessionTests {
    static let cmd: UInt64 = 0x0010_0000
    static let rightCmd = cmd | ModifierKey.rightCommand.deviceFlag
    static let leftCmd = cmd | ModifierKey.leftCommand.deviceFlag

    /// Keys the fake leader handles.
    static let bound: Set<String> = ["o", "m"]

    func run(_ session: inout ModifierHoldSession, _ event: KeyEvent) -> ModifierHoldSession.Decision {
        session.handle(event) { Self.bound.contains($0.characters ?? "") }
    }

    func press(_ char: String, code: UInt16, flags: UInt64 = rightCmd, isRepeat: Bool = false, secure: Bool = false) -> KeyEvent {
        .keyDown(KeyPress(keyCode: code, flags: flags, characters: char), isRepeat: isRepeat, secureInput: secure, time: 0)
    }

    let triggerDown = KeyEvent.flagsChanged(keyCode: 54, flags: rightCmd, time: 0)
    let triggerUp = KeyEvent.flagsChanged(keyCode: 54, flags: 0, time: 0)

    @Test func boundKeyIsConsumedWithItsKeyUp() {
        var s = ModifierHoldSession(key: .rightCommand)
        #expect(run(&s, triggerDown).effect == .armed)

        let down = run(&s, press("o", code: 31))
        #expect(down.consume)
        #expect(down.effect == .key(KeyPress(keyCode: 31, flags: Self.rightCmd, characters: "o")))
        #expect(run(&s, .keyUp(keyCode: 31)).consume)

        #expect(run(&s, press("m", code: 46)).consume)
        #expect(run(&s, triggerUp).effect == .released(keysPressed: 2))
    }

    @Test func unboundKeyPassesThroughAndEndsSession() {
        var s = ModifierHoldSession(key: .rightCommand)
        _ = run(&s, triggerDown)
        let copy = run(&s, press("c", code: 8)) // ⌘C
        #expect(!copy.consume)
        #expect(copy.effect == .cancel)
        // Even a bound key now goes to the app: this hold is a normal shortcut.
        #expect(!run(&s, press("o", code: 31)).consume)
        #expect(run(&s, triggerUp).effect == .none)
    }

    @Test func autorepeatIsConsumedWithoutRepeatingTheAction() {
        var s = ModifierHoldSession(key: .rightCommand)
        _ = run(&s, triggerDown)
        _ = run(&s, press("o", code: 31))
        let repeated = run(&s, press("o", code: 31, isRepeat: true))
        #expect(repeated == .init(consume: true, effect: .none))
        #expect(s.keysPressed == 1)
    }

    @Test func keysAfterReleaseAreNotConsumed() {
        var s = ModifierHoldSession(key: .rightCommand)
        _ = run(&s, triggerDown)
        _ = run(&s, triggerUp)
        #expect(!run(&s, press("o", code: 31, flags: 0)).consume)
    }

    @Test func keyUpAfterReleaseIsStillConsumed() {
        var s = ModifierHoldSession(key: .rightCommand)
        _ = run(&s, triggerDown)
        _ = run(&s, press("o", code: 31))
        _ = run(&s, triggerUp)
        #expect(run(&s, .keyUp(keyCode: 31)).consume)
    }

    @Test func otherSideDoesNotArm() {
        var s = ModifierHoldSession(key: .rightCommand)
        #expect(run(&s, .flagsChanged(keyCode: 55, flags: Self.leftCmd, time: 0)).effect == .none)
        #expect(!run(&s, press("o", code: 31, flags: Self.leftCmd)).consume)
    }

    @Test func triggerWithOtherModifierHeldDoesNotArm() {
        var s = ModifierHoldSession(key: .rightCommand)
        let opt: UInt64 = 0x0008_0000 | ModifierKey.leftOption.deviceFlag
        #expect(run(&s, .flagsChanged(keyCode: 54, flags: Self.rightCmd | opt, time: 0)).effect == .none)
        #expect(!run(&s, press("o", code: 31, flags: Self.rightCmd | opt)).consume)
    }

    @Test func otherCommandMidHoldCancels() {
        var s = ModifierHoldSession(key: .rightCommand)
        _ = run(&s, triggerDown)
        #expect(run(&s, .flagsChanged(keyCode: 55, flags: Self.rightCmd | Self.leftCmd, time: 0)).effect == .cancel)
        #expect(!run(&s, press("o", code: 31)).consume)
    }

    @Test func mouseDownCancels() {
        var s = ModifierHoldSession(key: .rightCommand)
        _ = run(&s, triggerDown)
        #expect(run(&s, .mouseDown(time: 0)).effect == .cancel)
        #expect(!run(&s, press("o", code: 31)).consume)
    }

    @Test func secureInputIsNeverConsumed() {
        var s = ModifierHoldSession(key: .rightCommand)
        _ = run(&s, triggerDown)
        let decision = run(&s, press("o", code: 31, secure: true))
        #expect(!decision.consume)
        #expect(decision.effect == .cancel)
    }

    @Test func shiftAndOptionMidHoldDoNotCancel() {
        var s = ModifierHoldSession(key: .rightCommand)
        _ = run(&s, triggerDown)
        let opt: UInt64 = 0x0008_0000 | ModifierKey.leftOption.deviceFlag
        #expect(run(&s, .flagsChanged(keyCode: 58, flags: Self.rightCmd | opt, time: 0)).effect == .none)
        #expect(run(&s, press("o", code: 31, flags: Self.rightCmd | opt)).consume)
    }
}
