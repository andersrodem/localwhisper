import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "waveform.and.mic")
                .font(.system(size: 48))
                .foregroundStyle(.blue)

            Text("LocalWhisper")
                .font(.title.bold())

            switch appState.state {
            case .downloadingModel(let progress):
                downloadingView(progress: progress)
            case .needsPermissions:
                permissionsView
            case .error(let message):
                errorView(message: message)
            default:
                if !appState.isModelLoaded {
                    Text("Setting up...")
                        .foregroundStyle(.secondary)
                    ProgressView()
                } else {
                    readyView
                }
            }
        }
        .padding(32)
        .frame(width: 400, height: 320)
    }

    @ViewBuilder
    private func downloadingView(progress: Double) -> some View {
        VStack(spacing: 12) {
            Text("Downloading Whisper model...")
                .font(.headline)
            Text("large-v3-turbo (~1.5 GB)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            ProgressView(value: progress)
                .frame(width: 240)
            Text("\(Int(progress * 100))%")
                .font(.system(.body, design: .monospaced))
                .foregroundStyle(.secondary)
        }
    }

    private var permissionsView: some View {
        VStack(spacing: 12) {
            Text("Permissions Required")
                .font(.headline)
            Text("LocalWhisper needs Accessibility permission for the global hotkey and auto-paste.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("Open System Settings") {
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
            }
            .buttonStyle(.borderedProminent)
        }
    }

    @ViewBuilder
    private func errorView(message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.title)
                .foregroundStyle(.orange)
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
    }

    private var readyView: some View {
        VStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.title)
                .foregroundStyle(.green)
            Text("Ready!")
                .font(.headline)
            Text("Press Option+Space to start dictating")
                .foregroundStyle(.secondary)
        }
    }
}
