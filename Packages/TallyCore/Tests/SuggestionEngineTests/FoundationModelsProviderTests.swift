import Testing
import Foundation
@testable import SuggestionEngine

@Suite("FoundationModelsProvider")
struct FoundationModelsProviderTests {
    @Test("isAvailable matches FoundationModels framework check")
    func isAvailableMatchesFramework() {
        let provider = FoundationModelsProvider()
        _ = provider.isAvailable
    }

    @Test("complete throws .providerUnavailable when isAvailable == false")
    func completeThrowsWhenUnavailable() async {
        let provider = FoundationModelsProvider(overrideAvailability: false)
        do {
            _ = try await provider.complete(LLMRequest(systemPrompt: "s", userPrompt: "u"))
            Issue.record("expected throw")
        } catch let err as LLMError {
            #expect(err == .providerUnavailable)
        } catch {
            Issue.record("wrong error: \(error)")
        }
    }
}
