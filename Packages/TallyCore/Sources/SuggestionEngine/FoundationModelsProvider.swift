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
            do {
                let response = try await session.respond(to: request.userPrompt)
                return LLMResponse(
                    providerID: providerID,
                    modelID: modelID,
                    rawText: response.content
                )
            } catch {
                throw LLMError.providerUnavailable
            }
        }
        throw LLMError.providerUnavailable
        #else
        throw LLMError.providerUnavailable
        #endif
    }
}
