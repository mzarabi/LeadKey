import Foundation

nonisolated struct DisplaySpaces: Equatable, Sendable {
    let identifier: String
    let spaces: [UInt64]
}

nonisolated enum SpaceSteps {
    static func steps(active: UInt64, target: UInt64, displays: [DisplaySpaces]) -> Int? {
        guard target != active,
              let display = displays.first(where: { $0.spaces.contains(active) }),
              let from = display.spaces.firstIndex(of: active),
              let to = display.spaces.firstIndex(of: target) else { return nil }
        return to - from
    }
}
