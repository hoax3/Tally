import Foundation

/// LLM provider that targets a local LM Studio server. LM Studio serves an
/// OpenAI-compatible chat completion endpoint at `http://localhost:1234`
/// out of the box. Unlike OpenAI itself, no API key is required — the
/// transport is plain HTTP on the loopback interface.
public struct LMStudioProvider: LLMProvider {
    /// Fetch the list of loaded models from the LM Studio server that
    /// `endpoint` points to. LM Studio only returns models that have been
    /// loaded into memory (or are configured for JIT load) — so a freshly
    /// started server with no model loaded returns an empty list.
    public static func listModels(
        endpoint: URL,
        session: URLSession = .shared
    ) async throws -> [String] {
        let modelsURL = try Self.deriveModelsURL(from: endpoint)
        var req = URLRequest(url: modelsURL)
        req.timeoutInterval = 10
        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw LLMError.http(
                status: (response as? HTTPURLResponse)?.statusCode ?? -1,
                body: body
            )
        }
        struct ModelsResponse: Decodable {
            struct Entry: Decodable { let id: String }
            let data: [Entry]
        }
        let decoded = try JSONDecoder().decode(ModelsResponse.self, from: data)
        // Hide embedding models from the chat-completion picker.
        return decoded.data
            .map { $0.id }
            .filter { !$0.lowercased().contains("embed") }
            .sorted()
    }

    private static func deriveModelsURL(from chatEndpoint: URL) throws -> URL {
        guard
            let scheme = chatEndpoint.scheme,
            let host = chatEndpoint.host
        else {
            throw LLMError.providerUnavailable
        }
        let port = chatEndpoint.port.map { ":\($0)" } ?? ""
        guard let url = URL(string: "\(scheme)://\(host)\(port)/v1/models") else {
            throw LLMError.providerUnavailable
        }
        return url
    }

    public nonisolated let providerID = "lm-studio"
    public let model: String
    private let session: URLSession
    private let endpoint: URL

    public init(
        model: String = "",
        session: URLSession = .shared,
        endpoint: URL = URL(string: "http://localhost:1234/v1/chat/completions")!
    ) {
        self.model = model
        self.session = session
        self.endpoint = endpoint
    }

    public func complete(_ request: LLMRequest) async throws -> LLMResponse {
        var urlReq = URLRequest(url: endpoint)
        urlReq.httpMethod = "POST"
        urlReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // Reasoning models on local hardware can easily take >60s. URLSession's
        // default is 60s — bump to 3 minutes so we don't false-timeout.
        urlReq.timeoutInterval = 180

        // Reasoning-capable models served via LM Studio (Qwen 3.x, DeepSeek-R1,
        // o1-style) emit a long `reasoning_content` stream before the final
        // `content`. With the default 256-token budget the answer never lands.
        // Give it enough headroom (caller's maxOutputTokens × 8, floored at 2048).
        let tokenBudget = max(request.maxOutputTokens * 8, 2048)
        let body: [String: Any] = [
            "model": model,
            "max_tokens": tokenBudget,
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
        let bodyStr = String(data: data, encoding: .utf8) ?? ""
        print("[Tally] LMStudioProvider raw response (status \(http.statusCode), \(data.count) bytes):")
        print(bodyStr.prefix(800))
        guard (200..<300).contains(http.statusCode) else {
            throw LLMError.http(status: http.statusCode, body: bodyStr)
        }

        // OpenAI-compatible response shape, plus the optional reasoning_content
        // field that LM Studio emits for o1-style reasoning models.
        struct Choice: Decodable {
            struct Message: Decodable {
                let content: String
                let reasoning_content: String?
            }
            let message: Message
            let finish_reason: String?
        }
        struct LMStudioResponse: Decodable {
            let model: String
            let choices: [Choice]
        }
        let decoded: LMStudioResponse
        do {
            decoded = try JSONDecoder().decode(LMStudioResponse.self, from: data)
        } catch {
            throw LLMError.decoding("lm-studio schema mismatch: \(error)")
        }
        let choice = decoded.choices.first
        var text = choice?.message.content ?? ""
        // If the model put everything in reasoning_content (and ran out of
        // tokens before emitting the answer), try to recover a JSON array
        // from the reasoning trace. Better than empty.
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           let reasoning = choice?.message.reasoning_content,
           let extracted = Self.extractJSONArray(from: reasoning)
        {
            text = extracted
        }
        if choice?.finish_reason == "length" {
            print("[Tally] LMStudioProvider: response truncated (finish_reason=length); consider increasing max_tokens")
        }
        return LLMResponse(providerID: providerID, modelID: decoded.model, rawText: text)
    }

    /// Find the first `[...]` substring that parses as a JSON array of strings.
    private static func extractJSONArray(from text: String) -> String? {
        guard let openIdx = text.firstIndex(of: "[") else { return nil }
        var depth = 0
        for i in text.indices[openIdx...] {
            let ch = text[i]
            if ch == "[" { depth += 1 }
            else if ch == "]" {
                depth -= 1
                if depth == 0 {
                    let slice = String(text[openIdx...i])
                    if let data = slice.data(using: .utf8),
                       let _ = try? JSONDecoder().decode([String].self, from: data) {
                        return slice
                    }
                }
            }
        }
        return nil
    }
}
