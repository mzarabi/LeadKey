import Foundation
import Testing
@testable import LeadKey

struct URLCommandTests {
    @Test(arguments: [
        ("leadkey://activate", URLCommand.activate),
        ("leadkey://hide", .hide),
        ("leadkey://reload", .reload),
        ("leadkey://config-reload", .reload),
        ("leadkey://settings", .settings),
        ("leadkey://navigate?keys=o,m", .navigate(keys: ["o", "m"], execute: true)),
        ("leadkey://navigate?keys=o&execute=false", .navigate(keys: ["o"], execute: false)),
    ])
    func parses(_ string: String, expected: URLCommand) throws {
        let url = try #require(URL(string: string))
        #expect(URLCommand(url: url) == expected)
    }

    @Test func rejectsOverlongKeySequences() throws {
        let keys = Array(repeating: "a", count: URLCommand.maxKeys + 1).joined(separator: ",")
        let url = try #require(URL(string: "leadkey://navigate?keys=\(keys)"))
        #expect(URLCommand(url: url) == nil)
    }

    @Test(arguments: ["leadkey://unknown", "leadkey://navigate", "https://activate", "leadkey://navigate?keys="])
    func rejects(_ string: String) throws {
        let url = try #require(URL(string: string))
        #expect(URLCommand(url: url) == nil)
    }
}
