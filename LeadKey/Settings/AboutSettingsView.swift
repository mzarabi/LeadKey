import AppKit
import SwiftUI

struct AboutSettingsView: View {
    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "Version \(short) (\(build))"
    }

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
        }
        .padding(32)
    }
}
