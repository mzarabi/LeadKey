import Testing
@testable import LeadKey

struct ModifierTapDetectorTests {
    // Flag bits as CGEventFlags reports them: device-independent mask plus the device-dependent bit.
    static let cmdMask: UInt64 = 0x0010_0000
    static let optMask: UInt64 = 0x0008_0000
    static let rightCmdDown = cmdMask | ModifierKey.rightCommand.deviceFlag
    static let leftCmdDown = cmdMask | ModifierKey.leftCommand.deviceFlag
    static let up: UInt64 = 0x100 // NX_NONCOALESCEDMASK, always present

    func fires(_ detector: inout ModifierTapDetector, _ event: ModifierTapDetector.Event) -> Bool {
        detector.handle(event)
    }

    func down(_ key: ModifierKey, flags: UInt64, at time: Double) -> ModifierTapDetector.Event {
        .flagsChanged(keyCode: key.keyCode, flags: flags | Self.up, time: time)
    }

    func release(_ key: ModifierKey, flags: UInt64 = 0, at time: Double) -> ModifierTapDetector.Event {
        .flagsChanged(keyCode: key.keyCode, flags: flags | Self.up, time: time)
    }

    @Test func singleTapFires() {
        var d = ModifierTapDetector(key: .rightCommand)
        #expect(!fires(&d, down(.rightCommand, flags: Self.rightCmdDown, at: 1.0)))
        #expect(fires(&d, release(.rightCommand, at: 1.1)))
    }

    @Test func chordWithKeyDoesNotFire() {
        var d = ModifierTapDetector(key: .rightCommand)
        _ = d.handle(down(.rightCommand, flags: Self.rightCmdDown, at: 1.0))
        _ = d.handle(.keyDown(time: 1.05))
        #expect(!fires(&d, release(.rightCommand, at: 1.1)))
    }

    @Test func mouseClickWhileHeldDoesNotFire() {
        var d = ModifierTapDetector(key: .rightCommand)
        _ = d.handle(down(.rightCommand, flags: Self.rightCmdDown, at: 1.0))
        _ = d.handle(.mouseDown(time: 1.05))
        #expect(!fires(&d, release(.rightCommand, at: 1.1)))
    }

    @Test func holdingTooLongDoesNotFire() {
        var d = ModifierTapDetector(key: .rightCommand, maxHoldDuration: 0.3)
        _ = d.handle(down(.rightCommand, flags: Self.rightCmdDown, at: 1.0))
        #expect(!fires(&d, release(.rightCommand, at: 1.5)))
    }

    @Test func otherSideDoesNotFire() {
        var d = ModifierTapDetector(key: .rightCommand)
        _ = d.handle(down(.leftCommand, flags: Self.leftCmdDown, at: 1.0))
        #expect(!fires(&d, release(.leftCommand, at: 1.1)))
    }

    @Test func otherModifierHeldDoesNotFire() {
        var d = ModifierTapDetector(key: .rightCommand)
        let optHeld = Self.optMask | ModifierKey.leftOption.deviceFlag
        _ = d.handle(down(.leftOption, flags: optHeld, at: 0.9))
        _ = d.handle(down(.rightCommand, flags: Self.rightCmdDown | optHeld, at: 1.0))
        #expect(!fires(&d, release(.rightCommand, flags: optHeld, at: 1.1)))
    }

    @Test func otherModifierPressedDuringTapDoesNotFire() {
        var d = ModifierTapDetector(key: .rightCommand)
        let optHeld = Self.optMask | ModifierKey.leftOption.deviceFlag
        _ = d.handle(down(.rightCommand, flags: Self.rightCmdDown, at: 1.0))
        _ = d.handle(down(.leftOption, flags: Self.rightCmdDown | optHeld, at: 1.02))
        _ = d.handle(release(.leftOption, flags: Self.rightCmdDown, at: 1.04))
        #expect(!fires(&d, release(.rightCommand, at: 1.1)))
    }

    @Test func recoversAfterChord() {
        var d = ModifierTapDetector(key: .rightCommand)
        _ = d.handle(down(.rightCommand, flags: Self.rightCmdDown, at: 1.0))
        _ = d.handle(.keyDown(time: 1.05))
        _ = d.handle(release(.rightCommand, at: 1.1))
        _ = d.handle(down(.rightCommand, flags: Self.rightCmdDown, at: 2.0))
        #expect(fires(&d, release(.rightCommand, at: 2.1)))
    }

    @Test func secondTapReportsAsDoubleTapWhenAsked() {
        var d = ModifierTapDetector(key: .rightCommand, doubleTapInterval: 0.4)
        d.reportsDoubleTap = true
        _ = d.detect(down(.rightCommand, flags: Self.rightCmdDown, at: 1.0))
        #expect(d.detect(release(.rightCommand, at: 1.08)) == .tap)
        _ = d.detect(down(.rightCommand, flags: Self.rightCmdDown, at: 1.2))
        #expect(d.detect(release(.rightCommand, at: 1.28)) == .doubleTap)
        // A third tap starts over.
        _ = d.detect(down(.rightCommand, flags: Self.rightCmdDown, at: 1.4))
        #expect(d.detect(release(.rightCommand, at: 1.48)) == .tap)
    }

    @Test func secondSlowTapIsJustATap() {
        var d = ModifierTapDetector(key: .rightCommand, doubleTapInterval: 0.4)
        d.reportsDoubleTap = true
        _ = d.detect(down(.rightCommand, flags: Self.rightCmdDown, at: 1.0))
        _ = d.detect(release(.rightCommand, at: 1.08))
        _ = d.detect(down(.rightCommand, flags: Self.rightCmdDown, at: 1.9))
        #expect(d.detect(release(.rightCommand, at: 2.0)) == .tap)
    }

    @Test func twoTapsAreTwoTapsByDefault() {
        var d = ModifierTapDetector(key: .rightCommand)
        for start in [1.0, 1.2] {
            _ = d.detect(down(.rightCommand, flags: Self.rightCmdDown, at: start))
            #expect(d.detect(release(.rightCommand, at: start + 0.08)) == .tap)
        }
    }

    @Test func doubleTapBrokenByKeyPress() {
        var d = ModifierTapDetector(key: .rightCommand)
        d.reportsDoubleTap = true
        _ = d.detect(down(.rightCommand, flags: Self.rightCmdDown, at: 1.0))
        _ = d.detect(release(.rightCommand, at: 1.08))
        _ = d.detect(.keyDown(time: 1.1))
        _ = d.detect(down(.rightCommand, flags: Self.rightCmdDown, at: 1.2))
        #expect(d.detect(release(.rightCommand, at: 1.28)) == .tap)
    }

    @Test func functionKeyTap() {
        var d = ModifierTapDetector(key: .function)
        _ = d.handle(down(.function, flags: ModifierKey.function.deviceFlag, at: 1.0))
        #expect(fires(&d, release(.function, at: 1.1)))
    }
}
