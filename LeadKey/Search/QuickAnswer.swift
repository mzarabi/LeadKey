import Foundation

/// Something typed into the launcher that has an answer to read: a sum such as `12*4`, or a number
/// and a unit such as `72f`, converted to its usual counterpart. Offline only, so no currencies.
nonisolated struct QuickAnswer: Equatable, Sendable {
    var input: String
    var output: String
    var symbol: String

    init?(_ query: String, locale: Locale = .current) {
        if let value = Calculator.evaluate(query.lowercased()) {
            input = query
            // No grouping, so a copied answer pastes as a number.
            output = value.formatted(FloatingPointFormatStyle<Double>(locale: locale)
                .grouping(.never).precision(.significantDigits(1...12)))
            symbol = "equal"
            return
        }
        let text = query.lowercased().filter { $0 != " " && $0 != "°" }
        let number = text.prefix { "0123456789.-".contains($0) }
        guard let value = Double(number), let pair = Self.pairs[String(text.dropFirst(number.count))] else { return nil }
        let converted = Measurement(value: value, unit: pair.from.unit).converted(to: pair.to.unit).value
        input = Self.format(value, pair.from.symbol, locale)
        output = Self.format(converted, pair.to.symbol, locale)
        symbol = "arrow.left.arrow.right"
    }

    private struct Side: Sendable {
        var unit: Dimension
        var symbol: String
    }

    private static let pairs: [String: (from: Side, to: Side)] = {
        let celsius = Side(unit: UnitTemperature.celsius, symbol: "°C")
        let fahrenheit = Side(unit: UnitTemperature.fahrenheit, symbol: "°F")
        let kilometers = Side(unit: UnitLength.kilometers, symbol: "km")
        let miles = Side(unit: UnitLength.miles, symbol: "mi")
        let meters = Side(unit: UnitLength.meters, symbol: "m")
        let feet = Side(unit: UnitLength.feet, symbol: "ft")
        let centimeters = Side(unit: UnitLength.centimeters, symbol: "cm")
        let inches = Side(unit: UnitLength.inches, symbol: "in")
        let kilograms = Side(unit: UnitMass.kilograms, symbol: "kg")
        let pounds = Side(unit: UnitMass.pounds, symbol: "lb")
        let grams = Side(unit: UnitMass.grams, symbol: "g")
        let ounces = Side(unit: UnitMass.ounces, symbol: "oz")
        let liters = Side(unit: UnitVolume.liters, symbol: "L")
        // US measures. Foundation's `.gallons` is close enough to the exact 3.785411784 L.
        let gallons = Side(unit: UnitVolume.gallons, symbol: "gal")
        let milliliters = Side(unit: UnitVolume.milliliters, symbol: "mL")
        let fluidOunces = Side(unit: UnitVolume.fluidOunces, symbol: "fl oz")
        let kilometersPerHour = Side(unit: UnitSpeed.kilometersPerHour, symbol: "km/h")
        let milesPerHour = Side(unit: UnitSpeed.milesPerHour, symbol: "mph")

        return [
            "c": (celsius, fahrenheit), "f": (fahrenheit, celsius),
            "km": (kilometers, miles), "mi": (miles, kilometers),
            "m": (meters, feet), "ft": (feet, meters),
            "cm": (centimeters, inches), "in": (inches, centimeters),
            "kg": (kilograms, pounds), "lb": (pounds, kilograms), "lbs": (pounds, kilograms),
            "g": (grams, ounces), "oz": (ounces, grams),
            "l": (liters, gallons), "gal": (gallons, liters),
            "ml": (milliliters, fluidOunces), "floz": (fluidOunces, milliliters),
            "kmh": (kilometersPerHour, milesPerHour), "km/h": (kilometersPerHour, milesPerHour),
            "kph": (kilometersPerHour, milesPerHour), "mph": (milesPerHour, kilometersPerHour),
        ]
    }()

    private static func format(_ value: Double, _ symbol: String, _ locale: Locale) -> String {
        let style = FloatingPointFormatStyle<Double>(locale: locale)
        let number = abs(value) < 1
            ? value.formatted(style.precision(.significantDigits(1...3)))
            : value.formatted(style.precision(.fractionLength(0...2)))
        return "\(number) \(symbol)"
    }
}
