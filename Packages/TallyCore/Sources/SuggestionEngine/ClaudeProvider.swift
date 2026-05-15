import Foundation

public struct ClaudeProvider: LLMProvider {
    public nonisolated let providerID = "claude"
    public let model: String
    private let apiKey: String
    private let session: URLSession
    private let endpoint: URL

    public init(
        apiKey: String,
        model: String = "claude-opus-4-7",
        session: URLSession = .shared,
        endpoint: URL = URL(string: "https://api.anthropic.com/v1/messages")!
    ) {
        self.apiKey = apiKey
        self.model = model
        self.session = session
        self.endpoint = endpoint
    }

    public func complete(_ request: LLMRequest) async throws -> LLMResponse {
        guard !apiKey.isEmpty else { throw LLMError.missingCredentials }

        var urlReq = URLRequest(url: endpoint)
        urlReq.httpMethod = "POST"
        urlReq.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        urlReq.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        urlReq.setValue("application/json", forHTTPHeaderField: "Content-Type")

        // Note: Anthropic deprecated `temperature` for newer Claude models
        // (e.g. claude-opus-4-7, which we default to), so we omit it. The
        // server uses its default sampling for the selected model.
        let body: [String: Any] = [
            "model": model,
            "max_tokens": request.maxOutputTokens,
            "system": request.systemPrompt,
            "messages": [
                ["role": "user", "content": request.userPrompt],
            ],
        ]
        urlReq.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: urlReq)
        guard let http = response as? HTTPURLResponse else {
            throw LLMError.providerUnavailable
        }
        guard (200..<300).contains(http.statusCode) else {
            let bodyStr = String(data: data, encoding: .utf8) ?? ""
            throw LLMError.http(status: http.statusCode, body: bodyStr)
        }

        struct ContentBlock: Decodable { let type: String; let text: String? }
        struct AnthropicResponse: Decodable {
            let id: String
            let model: String
            let content: [ContentBlock]
        }
        let decoded: AnthropicResponse
        do {
            decoded = try JSONDecoder().decode(AnthropicResponse.self, from: data)
        } catch {
            throw LLMError.decoding("anthropic schema mismatch: \(error)")
        }
        let text = decoded.content.compactMap { $0.text }.joined()
        return LLMResponse(providerID: providerID, modelID: decoded.model, rawText: text)
    }
}
