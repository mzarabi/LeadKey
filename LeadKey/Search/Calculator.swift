import Foundation

/// Arithmetic with `+ - * / ^`, brackets and `%`. `x` also multiplies.
/// Not `NSExpression`, which raises an uncatchable exception on half-typed input.
nonisolated struct Calculator {
    private var characters: [Character]
    private var index = 0
    private var operations = 0

    /// - Returns: `nil` unless the whole text is a finished calculation, so a bare number isn't one.
    static func evaluate(_ text: String) -> Double? {
        var parser = Calculator(characters: text.filter { $0 != " " }.map { $0 })
        guard let value = parser.sum(), parser.index == parser.characters.count,
              parser.operations > 0, value.isFinite else { return nil }
        return value
    }

    private mutating func take(_ options: Character...) -> Character? {
        guard index < characters.count, options.contains(characters[index]) else { return nil }
        defer { index += 1 }
        return characters[index]
    }

    private mutating func sum() -> Double? {
        guard var value = product() else { return nil }
        while let sign = take("+", "-") {
            guard let next = product() else { return nil }
            value = sign == "+" ? value + next : value - next
            operations += 1
        }
        return value
    }

    private mutating func product() -> Double? {
        guard var value = signed() else { return nil }
        while let sign = take("*", "x", "×", "/", "÷") {
            guard let next = signed() else { return nil }
            value = sign == "/" || sign == "÷" ? value / next : value * next
            operations += 1
        }
        return value
    }

    /// A leading minus applies after powers, so `-2^2` is -4.
    private mutating func signed() -> Double? {
        if take("-") != nil { return signed().map { -$0 } }
        return power()
    }

    private mutating func power() -> Double? {
        guard let base = operand() else { return nil }
        guard take("^") != nil else { return base }
        guard let exponent = signed() else { return nil }
        operations += 1
        return pow(base, exponent)
    }

    private mutating func operand() -> Double? {
        var value: Double
        if take("(") != nil {
            guard let inner = sum(), take(")") != nil else { return nil }
            value = inner
        } else {
            let start = index
            while take("0", "1", "2", "3", "4", "5", "6", "7", "8", "9", ".") != nil {}
            guard let number = Double(String(characters[start..<index])) else { return nil }
            value = number
        }
        while take("%") != nil {
            value /= 100
            operations += 1
        }
        return value
    }
}
