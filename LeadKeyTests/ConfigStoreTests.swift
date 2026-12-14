import Foundation
import Testing
@testable import LeadKey

@MainActor
struct ConfigStoreTests {
    private func makeDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appending(path: "leadkey-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private let node = Node(key: "o", label: nil, icon: nil, content: .action(Action(kind: .url, value: "https://example.com")))

    @Test func savesThroughASymlink() throws {
        let dir = try makeDirectory()
        let real = dir.appending(path: "real.yaml")
        let link = dir.appending(path: "config.yaml")
        try "- key: a\n  url: https://a.example\n".write(to: real, atomically: true, encoding: .utf8)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)

        let store = ConfigStore(url: link)
        store.reload()
        try store.save([node])

        let attributes = try FileManager.default.attributesOfItem(atPath: link.path)
        #expect(attributes[.type] as? FileAttributeType == .typeSymbolicLink)
        #expect(try String(contentsOf: real, encoding: .utf8).contains("example.com"))
    }

    @Test func backsUpAFileWithErrorsBeforeOverwriting() throws {
        let dir = try makeDirectory()
        let url = dir.appending(path: "config.yaml")
        let broken = "- key: [unclosed\n"
        try broken.write(to: url, atomically: true, encoding: .utf8)

        let store = ConfigStore(url: url)
        store.reload()
        #expect(store.loadError != nil)
        try store.save([node])

        #expect(try String(contentsOf: store.backupURL, encoding: .utf8) == broken)
    }

    @Test func aSecondBackupDoesNotReplaceTheFirst() throws {
        let dir = try makeDirectory()
        let url = dir.appending(path: "config.yaml")
        let store = ConfigStore(url: url)

        try "# first\n- key: a\n  url: https://a.example\n".write(to: url, atomically: true, encoding: .utf8)
        try store.save([node])
        try "# second\n- key: b\n  url: https://b.example\n".write(to: url, atomically: true, encoding: .utf8)
        try store.save([node])

        let backups = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".bak") }
        #expect(backups.count == 2)
    }

    @Test func rejectsOversizedConfigs() {
        let huge = String(repeating: "#", count: ConfigParser.maxBytes + 1)
        #expect(throws: ConfigParser.ParseError.self) { try ConfigParser.parse(huge) }
    }
}

struct AppCatalogNameTests {
    @Test func stripsOnlyATrailingAppSuffix() {
        #expect(AppCatalog.cleanName("Safari.app") == "Safari")
        #expect(AppCatalog.cleanName("Safari") == "Safari")
        #expect(AppCatalog.cleanName("Pocket.apps") == "Pocket.apps")
        #expect(AppCatalog.cleanName("Foo.app Helper") == "Foo.app Helper")
    }
}
