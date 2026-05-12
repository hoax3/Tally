import Foundation

public struct OpenAIProvider: LLMProvider {
    public nonisolated let providerID = "openai"
    public let model: String
    private let apiKey: String
    private let session: URLSession
    private let endpoint: URL

    public init(
        apiKey: String,
        model: String = "gpt-4o",
        session: URLSession = .shared,
        endpoint: URL = URL(string: "https://api.openai.com/v1/chat/completions")!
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
        urlReq.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        urlReq.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "model": model,
            "max_tokens": request.maxOutputTokens,
            "temperature": request.temperature,
            "messages": [
                ["role": "system", "content": request.systemPrompt],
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

        struct Choice: Decodable {
            struct Message: Decodable { let content: String }
            let message: Message
        }
        struct OpenAIResponse: Decodable {
            let id: String
            let model: String
            let choices: [Choice]
        }
        let decoded: OpenAIResponse
        do {
            decoded = try JSONDecoder().decode(OpenAIResponse.self, from: data)
        } catch {
            throw LLMError.decoding("openai schema mismatch: \(error)")
        }
        let text = decoded.choices.first?.message.content ?? ""
        return LLMResponse(providerID: providerID, modelID: decoded.model, rawText: text)
    }
}
