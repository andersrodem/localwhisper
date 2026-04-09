import AppKit
import AVFoundation
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let appState = AppState()
    private var hotkeyManager: HotkeyManager?
    private var recordingPanel: RecordingPanel?
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupHotkey()
        observeState()
        requestAccessibility()
        checkPermissionsAndLoadModel()
    }

    private func observeState() {
        appState.$state
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                switch state {
                case .recording, .transcribing:
                    self?.showRecordingPanel()
                default:
                    self?.hideRecordingPanel()
                }
            }
            .store(in: &cancellables)
    }

    private func setupHotkey() {
        let mgr = HotkeyManager(
            onToggle: { [weak self] language in
                DispatchQueue.main.async {
                    self?.appState.toggleRecording(language: language)
                }
            },
            onCancel: { [weak self] in
                DispatchQueue.main.async {
                    self?.appState.cancelRecording()
                }
            }
        )
        mgr.registerAll()
        hotkeyManager = mgr
        appState.hotkeyManager = mgr
    }

    private func requestAccessibility() {
        if !AXIsProcessTrusted() {
            let opts = [kAXTrustedCheckOptionPrompt.takeRetainedValue(): true] as CFDictionary
            AXIsProcessTrustedWithOptions(opts)
        }
    }

    private func checkPermissionsAndLoadModel() {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { granted in
                if granted {
                    Task { @MainActor [weak self] in
                        await self?.appState.setupModel()
                    }
                }
            }
        case .authorized:
            Task { await appState.setupModel() }
        default:
            appState.state = .needsPermissions
        }
    }

    func showRecordingPanel() {
        if recordingPanel == nil {
            recordingPanel = RecordingPanel(appState: appState)
        }
        recordingPanel?.show()
    }

    func hideRecordingPanel() {
        recordingPanel?.hide()
    }
}
