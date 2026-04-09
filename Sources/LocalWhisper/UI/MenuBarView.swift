import SwiftUI

struct MenuBarView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Status
            HStack {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                Text(statusText)
                    .font(.system(size: 12))
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            // Last transcription
            if !appState.lastTranscription.isEmpty {
                Divider()
                VStack(alignment: .leading, spacing: 2) {
                    Text("Last:")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                    Text(appState.lastTranscription)
                        .font(.system(size: 12))
                        .lineLimit(3)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
            }

            Divider()

            // Quick hotkey reference
            VStack(alignment: .leading, spacing: 2) {
                hotkeyRow("\u{2325}Space", "English")
                hotkeyRow("\u{2325}\u{21E7}Space", "Norwegian")
            }
            .font(.system(size: 11))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)

            Divider()

            Button("Settings...") {
                openWindow(id: "settings")
                NSApp.activate(ignoringOtherApps: true)
            }
            .keyboardShortcut(",")
            .padding(.horizontal, 12)
            .padding(.vertical, 6)

            Divider()

            Button("Quit LocalWhisper") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        }
        .frame(width: 260)
    }

    private var statusColor: Color {
        switch appState.state {
        case .idle where appState.isModelLoaded: return .green
        case .recording: return .red
        case .transcribing: return .orange
        case .downloadingModel, .loadingModel: return .blue
        default: return .gray
        }
    }

    private var statusText: String {
        switch appState.state {
        case .idle where appState.isModelLoaded:
            return "Ready"
        case .recording:
            return "Recording..."
        case .transcribing:
            return "Transcribing..."
        case .downloadingModel(let p):
            return "Downloading model: \(Int(p * 100))%"
        case .loadingModel:
            return "Loading model..."
        case .needsPermissions:
            return "Permissions needed"
        case .error(let msg):
            return msg
        default:
            return "Starting..."
        }
    }

    private func hotkeyRow(_ key: String, _ label: String) -> some View {
        HStack {
            Text(key).font(.system(size: 11, design: .monospaced))
            Spacer()
            Text(label).foregroundStyle(.secondary)
        }
    }
}
