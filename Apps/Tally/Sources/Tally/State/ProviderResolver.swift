import Foundation
import SuggestionEngine
import TallyStore

public struct ProviderResolver: Sendable {
    public static let claudeKeyName = "claude-api-key"
    public static let openAIKeyName = "openai-api-key"

    private let keychain: KeychainStore

    public init(keychain: KeychainStore) {
        self.keychain = keychain
    }

    public func resolve(_ settings: AppSettings) -> [any LLMProvider] {
        var chain: [any LLMProvider] = []
        switch settings.provider {
        case .foundationModels:
            chain.append(FoundationModelsProvider())
        case .claude:
            if let key = try? keychain.get(Self.claudeKeyName), !key.isEmpty {
                chain.append(ClaudeProvider(apiKey: key))
            }
            chain.append(FoundationModelsProvider())
        case .openai:
            if let key = try? keychain.get(Self.openAIKeyName), !key.isEmpty {
                chain.append(OpenAIProvider(apiKey: key))
            }
            chain.append(FoundationModelsProvider())
        case .ollama:
            if let url = URL(string: settings.ollamaEndpoint) {
                chain.append(OllamaProvider(model: settings.ollamaModel, endpoint: url))
            }
            chain.append(FoundationModelsProvider())
        case .lmStudio:
            if let url = URL(string: settings.lmStudioEndpoint) {
                chain.append(LMStudioProvider(model: settings.lmStudioModel, endpoint: url))
            }
            chain.append(FoundationModelsProvider())
        case .none:
            chain.append(FoundationModelsProvider())
        }
        return chain
    }
}
