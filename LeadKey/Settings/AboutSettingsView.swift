import AppKit
import SwiftUI

struct AboutSettingsView: View {
    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "Version \(short) (\(build))"
    }

    private static let repo = URL(string: "https://github.com/mzarabi/LeadKey")!

    var body: some View {
        VStack(spacing: 10) {
            Image(nsImage: NSImage(named: "AppIcon") ?? NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
            Text("LeadKey")
                .font(.title.weight(.semibold))
            Text(version)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            Text("Tap a key, type a sequence, get where you're going.")
                .foregroundStyle(.secondary)
                .padding(.top, 4)

            HStack(spacing: 16) {
                Link("GitHub", destination: Self.repo)
                Link("Report an Issue", destination: Self.repo.appending(path: "issues"))
                Link("Releases", destination: Self.repo.appending(path: "releases"))
                Link("License", destination: Self.repo.appending(path: "blob/main/LICENSE"))
            }
            .padding(.top, 8)

            Text("© 2026 Marcus Zarabi · MIT License")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .padding(.top, 4)
        }
        .padding(32)
    }
}
