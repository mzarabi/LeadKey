import Testing
@testable import LeadKey

struct SpaceStepsTests {
    private let displays = [
        DisplaySpaces(identifier: "a", spaces: [1, 19, 23]),
        DisplaySpaces(identifier: "b", spaces: [7, 8]),
    ]

    private static let cases: [(UInt64, UInt64, Int?)] = [
        (1, 19, 1),
        (1, 23, 2),
        (23, 1, -2),
        (19, 1, -1),
        (19, 19, nil),
        (1, 8, nil),
        (1, 99, nil),
        (99, 1, nil),
        (8, 7, -1),
    ]

    @Test(arguments: cases)
    func steps(active: UInt64, target: UInt64, expected: Int?) {
        #expect(SpaceSteps.steps(active: active, target: target, displays: displays) == expected)
    }
}
