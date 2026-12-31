import Foundation
import Testing
@testable import LeadKey

struct QuickAnswerTests {
    let locale = Locale(identifier: "en_US")

    @Test(arguments: [
        ("72f", "22.22 °C"), ("-40 °C", "-40 °F"), ("10km", "6.21 mi"), ("5 LB", "2.27 kg"),
        ("12in", "30.48 cm"), ("1gal", "3.79 L"), ("60mph", "96.56 km/h"), ("1g", "0.0353 oz"),
        ("12*4", "48"), ("2 + 3 x 4", "14"), ("(2+3)*4", "20"), ("0.1+0.2", "0.3"),
        ("-2^2", "-4"), ("2^-1", "0.5"), ("80*20%", "16"), ("1000*1000", "1000000"),
    ])
    func converts(query: String, output: String) {
        #expect(QuickAnswer(query, locale: locale)?.output == output)
    }

    @Test(arguments: ["", "72", "f", "1password", "72fx", "1.2.3km", "safari", "infkm", "-5", "12*", "(2+3", "1/0", "2x"])
    func ignoresEverythingElse(query: String) {
        #expect(QuickAnswer(query, locale: locale) == nil)
    }
}
