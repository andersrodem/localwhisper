import AVFoundation
import CoreAudio
import Accelerate

final class AudioRecorder: NSObject, AVAudioRecorderDelegate {
    private var recorder: AVAudioRecorder?
    private var levelTimer: Timer?
    private var levelCallback: ((Float) -> Void)?
    private(set) var lastError: String?

    private var recordingURL: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("localwhisper_recording.wav")
    }

    func startRecording(deviceID: AudioDeviceID?, levelCallback: @escaping (Float) -> Void) throws {
        lastError = nil
        self.levelCallback = levelCallback

        // Set input device if specified
        if let deviceID, deviceID != AudioDeviceManager.systemDefault {
            setSystemInputDevice(deviceID)
        }

        // Remove old recording
        try? FileManager.default.removeItem(at: recordingURL)

        // Record at 16kHz mono 16-bit PCM — exactly what WhisperKit needs
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatLinearPCM),
            AVSampleRateKey: 16000.0,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
        ]

        let rec = try AVAudioRecorder(url: recordingURL, settings: settings)
        rec.delegate = self
        rec.isMeteringEnabled = true

        guard rec.record() else {
            throw RecordingError.failedToStart
        }

        recorder = rec

        // Poll average power at ~60fps for responsive VU meter
        levelTimer = Timer.scheduledTimer(withTimeInterval: 0.016, repeats: true) { [weak self] _ in
            guard let self, let rec = self.recorder, rec.isRecording else { return }
            rec.updateMeters()
            // averagePower is more responsive than peakPower (no hold)
            let db = rec.averagePower(forChannel: 0)
            // Speech is typically -35 to -5 dB. Map to 0-1.
            let linear: Float
            if db <= -40 {
                linear = 0
            } else {
                linear = max(0, min(1, (db + 40) / 35))
            }
            levelCallback(linear)
        }
    }

    func stopRecording() -> [Float] {
        levelTimer?.invalidate()
        levelTimer = nil
        levelCallback = nil

        guard let rec = recorder else {
            lastError = "No active recording"
            return []
        }

        rec.stop()
        recorder = nil

        // Read the WAV file and convert to [Float] at 16kHz
        guard FileManager.default.fileExists(atPath: recordingURL.path) else {
            lastError = "Recording file not found"
            return []
        }

        do {
            let audioFile = try AVAudioFile(forReading: recordingURL)
            let frameCount = AVAudioFrameCount(audioFile.length)
            guard frameCount > 0 else {
                lastError = "Recording was empty"
                return []
            }

            guard let pcmBuffer = AVAudioPCMBuffer(
                pcmFormat: AVAudioFormat(
                    commonFormat: .pcmFormatFloat32,
                    sampleRate: 16000,
                    channels: 1,
                    interleaved: false
                )!,
                frameCapacity: frameCount
            ) else {
                lastError = "Failed to create audio buffer"
                return []
            }

            try audioFile.read(into: pcmBuffer)

            guard let channelData = pcmBuffer.floatChannelData else {
                lastError = "No audio data in buffer"
                return []
            }

            let samples = Array(UnsafeBufferPointer(
                start: channelData[0],
                count: Int(pcmBuffer.frameLength)
            ))

            // Clean up temp file
            try? FileManager.default.removeItem(at: recordingURL)

            return samples
        } catch {
            lastError = "Failed to read recording: \(error.localizedDescription)"
            return []
        }
    }

    func cancelRecording() {
        levelTimer?.invalidate()
        levelTimer = nil
        levelCallback = nil
        recorder?.stop()
        recorder = nil
        try? FileManager.default.removeItem(at: recordingURL)
    }

    private func setSystemInputDevice(_ deviceID: AudioDeviceID) {
        var id = deviceID
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectSetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address, 0, nil,
            UInt32(MemoryLayout<AudioDeviceID>.size),
            &id
        )
    }
}

enum RecordingError: LocalizedError {
    case noInput
    case failedToStart

    var errorDescription: String? {
        switch self {
        case .noInput: return "No audio input device available"
        case .failedToStart: return "Failed to start recording"
        }
    }
}
