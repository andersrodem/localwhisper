import Foundation
import WhisperKit

final class ModelManager {
    private static let modelVariant = "large-v3_turbo"
    private static let modelRepo = "argmaxinc/whisperkit-coreml"

    var modelFolder: String {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let modelsDir = appSupport.appendingPathComponent("LocalWhisper/Models")
        return modelsDir.path
    }

    var isModelDownloaded: Bool {
        let path = modelFolder
        guard FileManager.default.fileExists(atPath: path) else { return false }
        // Check for at least one .mlmodelc directory
        let contents = (try? FileManager.default.contentsOfDirectory(atPath: path)) ?? []
        return contents.contains { $0.hasSuffix(".mlmodelc") || $0.contains(Self.modelVariant) }
    }

    func ensureModel(progressCallback: @escaping (Double) -> Void) async throws -> String {
        // Check if model variant folder already exists
        let basePath = modelFolder
        let variantPath = basePath + "/" + Self.modelVariant

        if FileManager.default.fileExists(atPath: variantPath) {
            let contents = (try? FileManager.default.contentsOfDirectory(atPath: variantPath)) ?? []
            if !contents.isEmpty {
                progressCallback(1.0)
                return variantPath
            }
        }

        // Download the model
        let url = try await WhisperKit.download(
            variant: Self.modelVariant,
            from: Self.modelRepo,
            progressCallback: { progress in
                progressCallback(progress.fractionCompleted)
            }
        )

        return url.path
    }
}
