import Foundation
import Testing
@testable import LeadKey

struct CommentDetectionTests {
    @Test(arguments: [
        "# top comment\n- key: t\n  app: Terminal",
        "- key: t\n  app: Terminal   # inline",
        "- key: t\n  # indented\n  app: Terminal",
        "- { key: s, app: Safari } # flow",
        "- key: x\n  label: \"quoted\" # after quotes",
    ])
    func findsComments(_ yaml: String) {
        #expect(ConfigWriter.hasUserComments(yaml))
    }

    @Test(arguments: [
        "- key: t\n  app: Terminal",
        "- key: \"#\"\n  app: Terminal",
        "- key: g\n  url: https://github.com/?q=a#b",
        "- key: y\n  command: \"echo 'hi' # not a comment\"",
        "- key: y\n  command: 'echo \"a\" # still a string'",
        "- key: y\n  command: \"say \\\"x\\\" # escaped\"",
        "- key: y\n  command: echo it's#1",
    ])
    func ignoresHashesThatAreNotComments(_ yaml: String) {
        #expect(!ConfigWriter.hasUserComments(yaml))
    }

    @Test func apostropheInPlainScalarDoesNotHideComment() {
        #expect(ConfigWriter.hasUserComments("- key: y\n  label: it's here # comment"))
    }

    @Test func writerOutputHasNoUserComments() throws {
        let yaml = try ConfigWriter.yaml(for: ConfigWriterTests.sample)
        #expect(!ConfigWriter.hasUserComments(yaml))
        #expect(!ConfigWriter.hasUserComments(try ConfigWriter.yaml(for: [])))
    }

    @Test func starterConfigCountsAsCommented() throws {
        let url = try #require(Bundle.main.url(forResource: "DefaultConfig", withExtension: "yaml"))
        #expect(ConfigWriter.hasUserComments(try String(contentsOf: url, encoding: .utf8)))
    }
}

@MainActor
struct ConfigBackupTests {
    func tempConfig(_ text: String) throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appending(path: "config.yaml")
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    @Test func backsUpCommentedFileOnce() throws {
        let original = "# mine\n- key: t\n  app: Terminal\n"
        let url = try tempConfig(original)
        let store = ConfigStore(url: url)
        store.reload()

        try store.save(store.nodes)
        #expect(store.commentsBackedUp)
        #expect(try String(contentsOf: store.backupURL, encoding: .utf8) == original)
        #expect(!ConfigWriter.hasUserComments(try String(contentsOf: url, encoding: .utf8)))

        // The rewritten file has no comments, so the next save leaves the backup alone.
        store.commentsBackedUp = false
        try store.save(store.nodes + [Node(key: "f", content: .action(Action(kind: .folder, value: "~")))])
        #expect(!store.commentsBackedUp)
        #expect(try String(contentsOf: store.backupURL, encoding: .utf8) == original)
    }

    @Test func noBackupWithoutComments() throws {
        let url = try tempConfig("- key: t\n  app: Terminal\n")
        let store = ConfigStore(url: url)
        store.reload()
        try store.save(store.nodes)
        #expect(!store.commentsBackedUp)
        #expect(!FileManager.default.fileExists(atPath: store.backupURL.path))
    }
}

struct ShellEnvironmentTests {
    func output(_ prefix: String, _ entries: [String]) -> Data {
        var data = Data(prefix.utf8)
        data.append(0)
        data.append(Data(ShellEnvironment.marker.utf8))
        data.append(0)
        for entry in entries {
            data.append(Data(entry.utf8))
            data.append(0)
        }
        return data
    }

    @Test func parsesEntriesAfterMarker() throws {
        let data = output("Welcome back!\nnoise", [
            "PATH=/opt/homebrew/bin:/usr/bin",
            "MULTI=line one\nline two",
            "EQUALS=a=b",
            "SHLVL=2", "_=/usr/bin/env", "PWD=/Users/x",
        ])
        let env = try #require(ShellEnvironment.parse(data))
        #expect(env["PATH"] == "/opt/homebrew/bin:/usr/bin")
        #expect(env["MULTI"] == "line one\nline two")
        #expect(env["EQUALS"] == "a=b")
        #expect(env["SHLVL"] == nil && env["_"] == nil && env["PWD"] == nil)
    }

    @Test func rejectsOutputWithoutMarker() {
        #expect(ShellEnvironment.parse(Data("PATH=/usr/bin".utf8)) == nil)
        #expect(ShellEnvironment.parse(Data()) == nil)
    }

    @Test func capturesRealLoginShell() throws {
        let env = try #require(ShellEnvironment.capture())
        #expect(env["PATH"]?.isEmpty == false)
        #expect(env["HOME"] != nil)
    }
}
