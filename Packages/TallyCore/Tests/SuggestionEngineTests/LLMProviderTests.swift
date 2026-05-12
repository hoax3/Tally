import Testing
@testable import SuggestionEngine

@Suite("LLMProvider")
struct LLMProviderTests {
    @Test("LLMRequest.systemPrompt is non-empty by default")
    func defaultSystemPromptNonEmpty() {
        let req = LLMRequest(
            systemPrompt: "You are an assistant.",
            userPrompt: "Hi",
            maxOutputTokens: 256
        )
        #expect(req.systemPrompt.isEmpty == false)
    }

    @Test("LLMResponse stores the provider id and raw text")
    func llmResponseStoresFields() {
        let resp = LLMResponse(providerID: "claude", modelID: "claude-opus", rawText: "hello")
        #expect(resp.providerID == "claude")
        #expect(resp.modelID == "claude-opus")
        #expect(resp.rawText == "hello")
    }
}
