import Foundation

public struct LLMRequest: Sendable {
    public let systemPrompt: String
    public let userPrompt: String
    public let maxOutputTokens: Int
    public let temperature: Double

    public init(
        systemPrompt: String,
        userPrompt: String,
        maxOutputTokens: Int = 512,
        temperature: Double = 0.7
    ) {
        self.systemPrompt = systemPrompt
        self.userPrompt = userPrompt
        self.maxOutputTokens = maxOutputTokens
        self.temperature = temperature
    }
}

public struct LLMResponse: Equatable, Sendable {
    public let providerID: String
    public let modelID: String
    public let rawText: String

    public init(providerID: String, modelID: String, rawText: String) {
        self.providerID = providerID
        self.modelID = modelID
        self.rawText = rawText
    }
}

public enum LLMError: Error, Equatable {
    case missingCredentials
    case requestTimeout
    case providerUnavailable
    case generationFailed(providerID: String, message: String)
    case http(status: Int, body: String)
    case decoding(String)
}

public protocol LLMProvider: Sendable {
    var providerID: String { get }
    func complete(_ request: LLMRequest) async throws -> LLMResponse
}
