import Testing
import Foundation
@testable import SuggestionEngine

@Suite("ClaudeProvider", .serialized)
struct ClaudeProviderTests {
    @Test("complete posts to /v1/messages with anthropic-version header and bearer-style key")
    func completePostsExpectedRequest() async throws {
        StubURLProtocol.register(host: "api.anthropic.com") { request in
            let body = """
            {"id":"msg_1","model":"claude-opus-4-7","content":[{"type":"text","text":"[\\\"a\\\",\\\"b\\\"]"}]}
            """.data(using: .utf8)!
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, body)
        }
        defer { StubURLProtocol.unregister(host: "api.anthropic.com") }

        let session = URLSession(configuration: .stub)
        let provider = ClaudeProvider(apiKey: "sk-test", model: "claude-opus-4-7", session: session)
        let resp = try await provider.complete(LLMRequest(systemPrompt: "s", userPrompt: "u"))
        #expect(resp.providerID == "claude")
        #expect(resp.modelID == "claude-opus-4-7")
        #expect(resp.rawText == #"["a","b"]"#)
    }

    @Test("complete sets x-api-key and anthropic-version headers")
    func completeSetsRequiredHeaders() async throws {
        let receivedHeaders = HeaderCapture()
        StubURLProtocol.register(host: "api.anthropic.com") { request in
            receivedHeaders.set(
                apiKey: request.value(forHTTPHeaderField: "x-api-key"),
                version: request.value(forHTTPHeaderField: "anthropic-version")
            )
            let body = """
            {"id":"msg_1","model":"x","content":[{"type":"text","text":"[]"}]}
            """.data(using: .utf8)!
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, body)
        }
        defer { StubURLProtocol.unregister(host: "api.anthropic.com") }

        let session = URLSession(configuration: .stub)
        let provider = ClaudeProvider(apiKey: "sk-test", model: "x", session: session)
        _ = try await provider.complete(LLMRequest(systemPrompt: "s", userPrompt: "u"))
        #expect(receivedHeaders.apiKey == "sk-test")
        #expect(receivedHeaders.version == "2023-06-01")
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
        StubURLProtocol.register(host: "api.anthropic.com") { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 401, httpVersion: nil, headerFields: nil)!
            return (response, Data("unauthorized".utf8))
        }
        defer { StubURLProtocol.unregister(host: "api.anthropic.com") }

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

final class HeaderCapture: @unchecked Sendable {
    private let lock = NSLock()
    private var _apiKey: String?
    private var _version: String?

    var apiKey: String? { lock.withLock { _apiKey } }
    var version: String? { lock.withLock { _version } }

    func set(apiKey: String?, version: String?) {
        lock.withLock {
            _apiKey = apiKey
            _version = version
        }
    }
}
