import AppKit

/// The keys typed during one hold, each with the modifiers it was typed with, so deleting a
/// key also drops the modifiers that went with it.
struct HoldSequence {
    private(set) var keys: [String] = []
    private var modifiers: [NSEvent.ModifierFlags] = []

    var isEmpty: Bool { keys.isEmpty }
    /// ⌥ and ⌃ on the last key decide how it runs.
    var lastModifiers: NSEvent.ModifierFlags { modifiers.last ?? [] }

    mutating func append(_ key: String, modifiers flags: NSEvent.ModifierFlags) {
        keys.append(key)
        modifiers.append(flags)
    }

    mutating func removeLast() {
        guard !keys.isEmpty else { return }
        keys.removeLast()
        modifiers.removeLast()
    }

    mutating func clear() {
        keys = []
        modifiers = []
    }

    /// The keys with `key` typed next, to ask what typing it would mean.
    func adding(_ key: String) -> [String] { keys + [key] }
}
