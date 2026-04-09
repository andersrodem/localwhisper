import SwiftUI

@main
struct LocalWhisperApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuBarView()
                .environmentObject(appDelegate.appState)
        } label: {
            MenuBarIcon(appState: appDelegate.appState)
        }

        Window("LocalWhisper Settings", id: "settings") {
            SettingsView()
                .environmentObject(appDelegate.appState)
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)
    }
}

struct MenuBarIcon: View {
    @ObservedObject var appState: AppState

    var body: some View {
        switch appState.state {
        case .recording:
            Image(systemName: "waveform.circle.fill")
        case .transcribing:
            Image(systemName: "ellipsis.circle")
        case .downloadingModel, .loadingModel:
            Image(systemName: "arrow.down.circle")
        default:
            Image(systemName: "waveform")
        }
    }
}
