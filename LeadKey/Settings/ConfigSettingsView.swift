import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ConfigSettingsView: View {
    let model: AppModel

    private var config: ConfigStore { model.config }

    var body: some View {
        Form {
            Section("File") {
                LabeledContent("Location") {
                    Text((config.url.path as NSString).abbreviatingWithTildeInPath)
                        .textSelection(.enabled)
                        .truncationMode(.middle)
                        .lineLimit(1)
                }
                HStack {
                    Button("Open in Editor") { config.openInEditor() }
                    Button("Reveal in Finder") { config.revealInFinder() }
                    Spacer()
                    Menu("Change") {
                        Button("Choose File…", action: chooseFile)
                        Button("Use Default Location") { model.setConfigPath(Preferences.defaultConfigPath) }
                            .disabled(model.preferences.configPath == Preferences.defaultConfigPath)
                    }
                    .fixedSize()
                }
            }

            Section {
                if let error = config.loadError {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Couldn't load the config")
                            Text(error).font(.caption).foregroundStyle(.secondary)
                            if !config.nodes.isEmpty {
                                Text("Still using the last version that loaded.")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    } icon: {
                        Image(systemName: "xmark.octagon.fill").foregroundStyle(.red)
                    }
                } else {
                    Label {
                        Text("\(countLeaves(config.nodes)) actions in \(countGroups(config.nodes)) groups")
                    } icon: {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    }
                }
                ForEach(config.issues) { issue in
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(issue.pathDescription).font(.body.monospaced())
                            Text(issue.message).font(.caption).foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.yellow)
                    }
                }
            } header: {
                HStack {
                    Text("Status")
                    Spacer()
                    Button("Reload", systemImage: "arrow.clockwise") { config.reload() }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .help("Reload config")
                }
            } footer: {
                Text("Changes to the file are picked up automatically.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 500, height: 420)
    }

    private func chooseFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "yaml"), UTType(filenameExtension: "yml")].compactMap { $0 }
        panel.directoryURL = config.url.deletingLastPathComponent()
        panel.prompt = "Use This File"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        model.setConfigPath((url.path as NSString).abbreviatingWithTildeInPath)
    }

    private func countLeaves(_ nodes: [Node]) -> Int {
        nodes.reduce(0) { $0 + ($1.isGroup ? countLeaves($1.children) : 1) }
    }

    private func countGroups(_ nodes: [Node]) -> Int {
        nodes.reduce(0) { $0 + ($1.isGroup ? 1 + countGroups($1.children) : 0) }
    }
}
