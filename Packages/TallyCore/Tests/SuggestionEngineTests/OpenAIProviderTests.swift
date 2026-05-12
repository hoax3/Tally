import Testing
import Foundation
@testable import SuggestionEngine

@Suite("OpenAIProvider", .serialized)
struct OpenAIProviderTests {
    @Test("complete posts to chat/completions with bearer auth")
    func completePostsExpectedRequest() async throws {
        StubURLProtocol.register(host: "api.openai.com") { request in
            let body = """
            {"id":"chatcmpl-1","model":"gpt-4o","choices":[{"message":{"role":"assistant","content":"[\\\"a\\\"]"}}]}
            """.data(using: .utf8)!
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, body)
        }
        defer { StubURLProtocol.unregister(host: "api.openai.com") }

        let session = URLSession(configuration: .stub)
        let provider = OpenAIProvider(apiKey: "sk-test", model: "gpt-4o", session: session)
        let resp = try await provider.complete(LLMRequest(systemPrompt: "s", userPrompt: "u"))
        #expect(resp.providerID == "openai")
        #expect(resp.modelID == "gpt-4o")
        #expect(resp.rawText == #"["a"]"#)
    }

    @Test("complete sends Bearer token in Authorization header")
    func completeSendsBearerAuth() async throws {
        let captured = AuthCapture()
        StubURLProtocol.register(host: "api.openai.com") { request in
            captured.set(request.value(forHTTPHeaderField: "Authorization"))
            let body = """
            {"id":"x","model":"x","choices":[{"message":{"role":"assistant","content":"[]"}}]}
            """.data(using: .utf8)!
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, body)
        }
        defer { StubURLProtocol.unregister(host: "api.openai.com") }

        let session = URLSession(configuration: .stub)
        let provider = OpenAIProvider(apiKey: "sk-test", model: "x", session: session)
        _ = try await provider.complete(LLMRequest(systemPrompt: "s", userPrompt: "u"))
        #expect(captured.value == "Bearer sk-test")
    }

    @Test("complete throws .missingCredentials on empty key")
    func emptyKey() async {
        let provider = OpenAIProvider(apiKey: "", model: "x", session: .shared)
        do {
            _ = try await provider.complete(LLMRequest(systemPrompt: "s", userPrompt: "u"))
            Issue.record("expected throw")
        } catch let err as LLMError {
            #expect(err == .missingCredentials)
        } catch {
            Issue.record("wrong error: \(error)")
        }
    }
}

final class AuthCapture: @unchecked Sendable {
    private let lock = NSLock()
    private var _value: String?

    var value: String? { lock.withLock { _value } }

    func set(_ v: String?) {
        lock.withLock { _value = v }
    }
}
