import Foundation
import Testing
@testable import LeadKey

@MainActor
struct FileWatcherTests {
    private func tempFile() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appending(path: "leadkey-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = dir.appending(path: "config.yaml")
        try "- { key: a, url: https://a.com }".write(to: file, atomically: false, encoding: .utf8)
        return file
    }

    /// Waits on the main actor until `condition` is true or the timeout passes.
    private func waitUntil(timeout: Duration = .seconds(3), _ condition: () -> Bool) async -> Bool {
        let deadline = ContinuousClock.now + timeout
        while ContinuousClock.now < deadline {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return condition()
    }

    @Test func noticesInPlaceWrite() async throws {
        let file = try tempFile()
        var changes = 0
        let watcher = FileWatcher(url: file) { changes += 1 }

        let handle = try FileHandle(forWritingTo: file)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data("\n".utf8))
        try handle.close()

        #expect(await waitUntil { changes > 0 })
        _ = watcher
    }

    @Test func survivesAtomicReplace() async throws {
        let file = try tempFile()
        var changes = 0
        let watcher = FileWatcher(url: file) { changes += 1 }

        // Editors save by writing a temp file and renaming it over the original.
        try "- { key: b, url: https://b.com }".write(to: file, atomically: true, encoding: .utf8)
        #expect(await waitUntil { changes >= 1 })

        // A second save must still be noticed, proving the watcher re-armed on the new file.
        let before = changes
        try "- { key: c, url: https://c.com }".write(to: file, atomically: true, encoding: .utf8)
        #expect(await waitUntil { changes > before })
        _ = watcher
    }

    @Test func configStoreReloadsOnSave() async throws {
        let file = try tempFile()
        let store = ConfigStore(url: file)
        store.start()
        #expect(store.nodes.map(\.key) == ["a"])

        try "- { key: z, url: https://z.com }".write(to: file, atomically: true, encoding: .utf8)
        #expect(await waitUntil { store.nodes.map(\.key) == ["z"] })

        // A broken save keeps the last good tree and reports the error.
        try "- key: [oops".write(to: file, atomically: true, encoding: .utf8)
        #expect(await waitUntil { store.loadError != nil })
        #expect(store.nodes.map(\.key) == ["z"])
    }
}
