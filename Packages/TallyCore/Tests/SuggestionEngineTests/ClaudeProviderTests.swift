import Testing
import Foundation
@testable import SuggestionEngine

@Suite("ClaudeProvider", .serialized)
struct ClaudeProviderTests {
    @Test("complete posts to /v1/messages with anthropic-version header and bearer-style key")
    func completePostsExpectedRequest() async throws {
        StubURLProtocol.handler = { request in
            #expect(request.url?.absoluteString == "https://api.anthropic.com/v1/messages")
            #expect(request.httpMethod == "POST")
            #expect(request.value(forHTTPHeaderField: "x-api-key") == "sk-test")
            #expect(request.value(forHTTPHeaderField: "anthropic-version") == "2023-06-01")
            let body = """
            {"id":"msg_1","model":"claude-opus-4-7","content":[{"type":"text","text":"[\\\"a\\\",\\\"b\\\"]"}]}
            """.data(using: .utf8)!
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, body)
        }
        let session = URLSession(configuration: .stub)
        let provider = ClaudeProvider(apiKey: "sk-test", model: "claude-opus-4-7", session: session)
        let resp = try await provider.complete(LLMRequest(systemPrompt: "s", userPrompt: "u"))
        #expect(resp.providerID == "claude")
        #expect(resp.modelID == "claude-opus-4-7")
        #expect(resp.rawText == #"["a","b"]"#)
    }

    @Test("complete throws .missingCredentials on empty key")
    func completeThrowsOnEmptyKey() async {
        let provider = ClaudeProvider(apiKey: "", model: "x", session: .shared)
        do {
            _ = try await provider.complete(LLMRequest(systemPrompt: "s", userPrompt: "u"))
            Issue.record("expected throw")
        } catch let err as LLMError {
            #expect(err == .missingCredentials)
        } catch {
            Issue.record("wrong error: \(error)")
        }
    }

    @Test("complete throws .http on non-200")
    func completeThrowsOnHTTPError() async {
        StubURLProtocol.handler = { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 401, httpVersion: nil, headerFields: nil)!
            return (response, Data("unauthorized".utf8))
        }
        let session = URLSession(configuration: .stub)
        let provider = ClaudeProvider(apiKey: "sk-bad", model: "x", session: session)
        do {
            _ = try await provider.complete(LLMRequest(systemPrompt: "s", userPrompt: "u"))
            Issue.record("expected throw")
        } catch let err as LLMError {
            if case .http(let status, _) = err {
                #expect(status == 401)
            } else {
                Issue.record("wrong error: \(err)")
            }
        } catch {
            Issue.record("wrong error: \(error)")
        }
    }
}
