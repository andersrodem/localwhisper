import AppKit
import Foundation
import Combine
import Carbon.HIToolbox
import CoreAudio
import ServiceManagement

@MainActor
final class AppState: ObservableObject {
    enum State: Equatable {
        case idle
        case recording
        case transcribing
        case downloadingModel(progress: Double)
        case loadingModel
        case needsPermissions
        case error(String)

        static func == (lhs: State, rhs: State) -> Bool {
            switch (lhs, rhs) {
            case (.idle, .idle), (.recording, .recording), (.transcribing, .transcribing),
                 (.needsPermissions, .needsPermissions), (.loadingModel, .loadingModel):
                return true
            case (.downloadingModel(let a), .downloadingModel(let b)):
                return a == b
            case (.error(let a), .error(let b)):
                return a == b
            default:
                return false
            }
        }
    }

    // MARK: - State
    @Published var state: State = .idle
    @Published var audioLevel: Float = 0
    @Published var audioLevelHistory: [Float] = []
    @Published var recordingDuration: TimeInterval = 0
    @Published var isModelLoaded = false
    @Published var lastTranscription: String = ""

    // MARK: - Settings (persisted)
    @Published var selectedLanguage: String {
        didSet { UserDefaults.standard.set(selectedLanguage, forKey: "selectedLanguage") }
    }
    @Published var hotkeyCode: UInt16 {
        didSet { UserDefaults.standard.set(Int(hotkeyCode), forKey: "hotkeyCode") }
    }
    @Published var hotkeyModifiers: UInt {
        didSet { UserDefaults.standard.set(Int(hotkeyModifiers), forKey: "hotkeyModifiers") }
    }
    @Published var isRecordingHotkey = false {
        didSet { UserDefaults.standard.set(isRecordingHotkey, forKey: "isRecordingHotkey") }
    }

    // MARK: - Custom vocabulary (per language)
    @Published var englishVocabulary: [String] {
        didSet { UserDefaults.standard.set(englishVocabulary, forKey: "englishVocabulary") }
    }
    @Published var norwegianVocabulary: [String] {
        didSet { UserDefaults.standard.set(norwegianVocabulary, forKey: "norwegianVocabulary") }
    }

    func vocabularyFor(language: String?) -> [String] {
        switch language {
        case "en": return englishVocabulary
        case "no": return norwegianVocabulary
        default: return englishVocabulary + norwegianVocabulary
        }
    }

    // MARK: - Microphone
    @Published var availableMicrophones: [AudioInputDevice] = []
    @Published var selectedMicrophoneUID: String {
        didSet { UserDefaults.standard.set(selectedMicrophoneUID, forKey: "selectedMicrophoneUID") }
    }

    var selectedDeviceID: AudioDeviceID? {
        if selectedMicrophoneUID == "default" { return nil }
        return AudioDeviceManager.deviceID(forUID: selectedMicrophoneUID)
    }

    private var recordingTimer: Timer?

    let audioRecorder = AudioRecorder()
    let transcriptionEngine = TranscriptionEngine()
    let pasteSimulator = PasteSimulator()

    // MARK: - Available languages
    static let languages: [(code: String, name: String)] = [
        ("auto", "Auto-detect"),
        ("en", "English"),
        ("no", "Norwegian"),
        ("sv", "Swedish"),
        ("da", "Danish"),
        ("de", "German"),
        ("fr", "French"),
        ("es", "Spanish"),
        ("it", "Italian"),
        ("pt", "Portuguese"),
        ("nl", "Dutch"),
        ("pl", "Polish"),
        ("ja", "Japanese"),
        ("zh", "Chinese"),
        ("ko", "Korean"),
        ("ar", "Arabic"),
        ("hi", "Hindi"),
        ("ru", "Russian"),
        ("uk", "Ukrainian"),
        ("fi", "Finnish"),
    ]

    // Default hotkey: Option+Shift+Space
    private static let defaultHotkeyCode: UInt16 = 49 // Space
    private static let defaultHotkeyModifiers = UInt(CGEventFlags([.maskAlternate, .maskShift]).rawValue)

    // MARK: - Init
    init() {
        self.selectedLanguage = UserDefaults.standard.string(forKey: "selectedLanguage") ?? "auto"
        self.selectedMicrophoneUID = UserDefaults.standard.string(forKey: "selectedMicrophoneUID") ?? "default"
        self.englishVocabulary = UserDefaults.standard.stringArray(forKey: "englishVocabulary") ?? []
        self.norwegianVocabulary = UserDefaults.standard.stringArray(forKey: "norwegianVocabulary") ?? []

        let savedCode = UserDefaults.standard.integer(forKey: "hotkeyCode")
        let savedMods = UserDefaults.standard.integer(forKey: "hotkeyModifiers")
        self.hotkeyCode = savedCode != 0 ? UInt16(savedCode) : Self.defaultHotkeyCode
        self.hotkeyModifiers = savedMods != 0 ? UInt(savedMods) : Self.defaultHotkeyModifiers

        refreshMicrophones()

        // Enable launch at login on first run
        if !UserDefaults.standard.bool(forKey: "hasLaunchedBefore") {
            UserDefaults.standard.set(true, forKey: "hasLaunchedBefore")
            try? SMAppService.mainApp.register()
        }
    }

    func refreshMicrophones() {
        availableMicrophones = AudioDeviceManager.listInputDevices()
    }

    // MARK: - Hotkey display
    var hotkeyDisplayString: String {
        var parts: [String] = []
        let flags = CGEventFlags(rawValue: UInt64(hotkeyModifiers))
        if flags.contains(.maskControl) { parts.append("\u{2303}") }
        if flags.contains(.maskAlternate) { parts.append("\u{2325}") }
        if flags.contains(.maskShift) { parts.append("\u{21E7}") }
        if flags.contains(.maskCommand) { parts.append("\u{2318}") }
        parts.append(keyCodeToString(hotkeyCode))
        return parts.joined()
    }

    func updateHotkey(code: UInt16, modifiers: CGEventFlags) {
        hotkeyCode = code
        hotkeyModifiers = UInt(modifiers.rawValue)
        isRecordingHotkey = false
    }

    /// Set by AppDelegate so we can manage Escape registration
    var hotkeyManager: HotkeyManager?
    private var didPauseMedia = false
    private var recordingLanguage: String?

    // MARK: - Recording
    func toggleRecording(language: String? = nil) {
        switch state {
        case .recording:
            stopRecording()
        case .idle where isModelLoaded:
            recordingLanguage = language
            startRecording()
        case .error:
            Task { await setupModel() }
        default:
            NSSound.beep()
        }
    }

    func cancelRecording() {
        guard state == .recording else { return }
        audioRecorder.cancelRecording()
        hotkeyManager?.unregisterEscape()
        stopTimer()
        resumeMediaIfNeeded()
        state = .idle
        audioLevel = 0
        recordingDuration = 0
    }

    private func startRecording() {
        guard isModelLoaded else { return }
        pasteSimulator.saveTargetApp()
        didPauseMedia = MediaController.muteOutput()
        doStartRecording()
    }

    private func doStartRecording() {
        do {

            audioLevelHistory = []
            try audioRecorder.startRecording(deviceID: selectedDeviceID) { [weak self] level in
                Task { @MainActor in
                    self?.audioLevel = level
                    self?.audioLevelHistory.append(level)
                }
            }
            state = .recording
            recordingDuration = 0
            startTimer()
            hotkeyManager?.registerEscape()
        } catch {
            resumeMediaIfNeeded()
            state = .error("Failed to start recording: \(error.localizedDescription)")
        }
    }

    private func stopRecording() {
        let buffer = audioRecorder.stopRecording()
        hotkeyManager?.unregisterEscape()
        stopTimer()
        audioLevel = 0

        guard !buffer.isEmpty else {
            resumeMediaIfNeeded()
            let reason = audioRecorder.lastError ?? "No audio captured - check microphone permissions"
            state = .error(reason)
            Task {
                try? await Task.sleep(for: .seconds(3))
                if case .error = state { state = .idle }
            }
            return
        }

        state = .transcribing
        let lang = recordingLanguage ?? (selectedLanguage == "auto" ? nil : selectedLanguage)
        let vocab = vocabularyFor(language: lang)

        Task {
            do {
                let text = try await transcriptionEngine.transcribe(
                    audioBuffer: buffer,
                    language: lang,
                    promptWords: vocab
                )
                resumeMediaIfNeeded()
                guard !text.isEmpty else {
                    state = .idle
                    return
                }
                lastTranscription = text
                state = .idle // Hide overlay first
                pasteSimulator.pasteText(text) // Paste fires after 250ms delay
            } catch {
                resumeMediaIfNeeded()
                state = .error("Transcription failed: \(error.localizedDescription)")
                try? await Task.sleep(for: .seconds(3))
                state = .idle
            }
        }
    }

    private func startTimer() {
        let start = Date()
        recordingTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.recordingDuration = Date().timeIntervalSince(start)
            }
        }
    }

    private func stopTimer() {
        recordingTimer?.invalidate()
        recordingTimer = nil
    }

    private func resumeMediaIfNeeded() {
        guard didPauseMedia else { return }
        didPauseMedia = false
        MediaController.unmuteOutput()
    }

    func setupModel() async {
        do {
            try await transcriptionEngine.setup { [weak self] progress in
                Task { @MainActor in
                    self?.state = .downloadingModel(progress: progress)
                }
            } onLoadingModel: { [weak self] in
                Task { @MainActor in
                    self?.state = .loadingModel
                }
            }
            isModelLoaded = true
            state = .idle
        } catch {
            state = .error("Model setup failed: \(error.localizedDescription)")
        }
    }
}

private func keyCodeToString(_ keyCode: UInt16) -> String {
    let mapping: [UInt16: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X",
        8: "C", 9: "V", 11: "B", 12: "Q", 13: "W", 14: "E", 15: "R",
        16: "Y", 17: "T", 31: "O", 32: "U", 34: "I", 35: "P", 37: "L",
        38: "J", 40: "K", 45: "N", 46: "M",
        49: "Space", 36: "\u{21A9}", 48: "\u{21E5}", 51: "\u{232B}", 53: "\u{238B}",
        123: "\u{2190}", 124: "\u{2192}", 125: "\u{2193}", 126: "\u{2191}",
    ]
    return mapping[keyCode] ?? "Key\(keyCode)"
}
