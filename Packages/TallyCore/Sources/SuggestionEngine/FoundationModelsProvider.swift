import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

public struct FoundationModelsProvider: LLMProvider {
    public nonisolated let providerID = "foundation-models"
    public let modelID: String
    private let overrideAvailability: Bool?

    public init(modelID: String = "system-default", overrideAvailability: Bool? = nil) {
        self.modelID = modelID
        self.overrideAvailability = overrideAvailability
    }

    public var isAvailable: Bool {
        if let override = overrideAvailability { return override }
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            return SystemLanguageModel.default.isAvailable
        }
        return false
        #else
        return false
        #endif
    }

    public func complete(_ request: LLMRequest) async throws -> LLMResponse {
        guard isAvailable else { throw LLMError.providerUnavailable }

        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            let session = LanguageModelSession(instructions: { request.systemPrompt })
            let options = GenerationOptions(maximumResponseTokens: request.maxOutputTokens)
            do {
                let response = try await session.respond(to: request.userPrompt, options: options)
                return LLMResponse(
                    providerID: providerID,
                    modelID: modelID,
                    rawText: response.content
                )
            } catch {
                throw Self.mapGenerationError(error)
            }
        }
        throw LLMError.providerUnavailable
        #else
        throw LLMError.providerUnavailable
        #endif
    }

    #if canImport(FoundationModels)
    @available(macOS 26.0, *)
    private static func mapGenerationError(_ error: Error) -> LLMError {
        if let genError = error as? LanguageModelSession.GenerationError {
            switch genError {
            case .unsupportedLanguageOrLocale:
                return .generationFailed(
                    providerID: "foundation-models",
                    message: "Unsupported language or locale for on-device model."
                )
            case .exceededContextWindowSize:
                return .generationFailed(
                    providerID: "foundation-models",
                    message: "Prompt exceeded the on-device model context window."
                )
            default:
                return .generationFailed(
                    providerID: "foundation-models",
                    message: String(describing: genError)
                )
            }
        }
        return .generationFailed(
            providerID: "foundation-models",
            message: String(describing: error)
        )
    }
    #else
    private static func mapGenerationError(_ error: Error) -> LLMError {
        .generationFailed(providerID: "foundation-models", message: String(describing: error))
    }
    #endif
}
