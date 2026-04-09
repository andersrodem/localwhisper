import Foundation
import WhisperKit

final class TranscriptionEngine {
    private var pipe: WhisperKit?

    var isLoaded: Bool { pipe != nil }

    func setup(
        progressCallback: @escaping (Double) -> Void,
        onLoadingModel: @escaping () -> Void
    ) async throws {
        let computeOptions = ModelComputeOptions(
            melCompute: .cpuAndGPU,
            audioEncoderCompute: .cpuAndGPU,
            textDecoderCompute: .cpuAndNeuralEngine,
            prefillCompute: .cpuAndGPU
        )

        // Try explicit download with progress (up to 3 retries)
        var modelURL: URL?
        for attempt in 1...3 {
            do {
                modelURL = try await WhisperKit.download(
                    variant: "large-v3_turbo",
                    from: "argmaxinc/whisperkit-coreml",
                    progressCallback: { progress in
                        progressCallback(progress.fractionCompleted)
                    }
                )
                break
            } catch {
                if attempt == 3 { throw error }
                try await Task.sleep(for: .seconds(2 * attempt))
            }
        }

        onLoadingModel()

        if let modelURL {
            // Load from the downloaded path
            let config = WhisperKitConfig(
                modelFolder: modelURL.path,
                computeOptions: computeOptions,
                prewarm: true,
                load: true,
                download: false
            )
            pipe = try await WhisperKit(config)
        } else {
            // Fallback: let WhisperKit handle download + load
            let config = WhisperKitConfig(
                model: "large-v3_turbo",
                computeOptions: computeOptions,
                prewarm: true,
                load: true,
                download: true
            )
            pipe = try await WhisperKit(config)
        }
    }

    func transcribe(audioBuffer: [Float], language: String? = nil, promptWords: [String] = []) async throws -> String {
        guard let pipe else {
            throw TranscriptionError.modelNotLoaded
        }

        // Encode prompt words into tokens to bias recognition
        var promptTokens: [Int]?
        if !promptWords.isEmpty, let tokenizer = pipe.tokenizer {
            let promptText = " " + promptWords.joined(separator: ", ")
            let tokens = tokenizer.encode(text: promptText)
            let specialBegin = tokenizer.specialTokens.specialTokenBegin
            promptTokens = tokens.filter { $0 < specialBegin }
        }

        let options = DecodingOptions(
            task: .transcribe,
            language: language,
            temperature: 0.0,
            skipSpecialTokens: true,
            promptTokens: promptTokens,
            noSpeechThreshold: 0.6
        )

        let results = try await pipe.transcribe(
            audioArray: audioBuffer,
            decodeOptions: options
        )

        let text: String = results.first?.text ?? ""
        return text.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
    }

    func unload() async {
        await pipe?.unloadModels()
        pipe = nil
    }
}

enum TranscriptionError: LocalizedError {
    case modelNotLoaded

    var errorDescription: String? {
        switch self {
        case .modelNotLoaded:
            return "Whisper model is not loaded"
        }
    }
}
