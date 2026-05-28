import Foundation

/// LLM provider that targets a local Ollama server. Ollama runs at
/// `http://localhost:11434` by default and serves a native chat API at
/// `/api/chat`. Unlike Claude/OpenAI, Ollama requires no API key — the
/// transport is plain HTTP on the loopback interface.
public struct OllamaProvider: LLMProvider {
    /// Fetch the list of installed models from the same Ollama server that
    /// `endpoint` points to. Used by Settings + the first-run wizard to show
    /// a dropdown instead of asking the user to type the model name.
    public static func listModels(
        endpoint: URL,
        session: URLSession = .shared
    ) async throws -> [String] {
        let tagsURL = try Self.deriveTagsURL(from: endpoint)
        var req = URLRequest(url: tagsURL)
        req.timeoutInterval = 10
        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw LLMError.http(
                status: (response as? HTTPURLResponse)?.statusCode ?? -1,
                body: body
            )
        }
        struct TagsResponse: Decodable {
            struct Entry: Decodable { let name: String }
            let models: [Entry]
        }
        let decoded = try JSONDecoder().decode(TagsResponse.self, from: data)
        return decoded.models.map { $0.name }.sorted()
    }

    private static func deriveTagsURL(from chatEndpoint: URL) throws -> URL {
        guard
            let scheme = chatEndpoint.scheme,
            let host = chatEndpoint.host
        else {
            throw LLMError.providerUnavailable
        }
        let port = chatEndpoint.port.map { ":\($0)" } ?? ""
        guard let url = URL(string: "\(scheme)://\(host)\(port)/api/tags") else {
            throw LLMError.providerUnavailable
        }
        return url
    }

    public nonisolated let providerID = "ollama"
    public let model: String
    private let session: URLSession
    private let endpoint: URL

    public init(
        model: String = "gemma4",
        session: URLSession = .shared,
        endpoint: URL = URL(string: "http://localhost:11434/api/chat")!
    ) {
        self.model = model
        self.session = session
        self.endpoint = endpoint
    }

    public func complete(_ request: LLMRequest) async throws -> LLMResponse {
        var urlReq = URLRequest(url: endpoint)
        urlReq.httpMethod = "POST"
        urlReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // Local reasoning models can take >60s; bump from URLSession's default
        // so we don't false-timeout.
        urlReq.timeoutInterval = 180

        // Reasoning-capable Ollama models (gemma4, deepseek-r1, qwen, etc.)
        // emit a separate `thinking` stream and a final `content`. Their
        // thinking can eat hundreds of tokens before the answer arrives, so
        // we give them generous headroom (caller's maxOutputTokens × 8,
        // floored at 2048). `think: false` is a hint to disable reasoning
        // when the server supports it — older Ollama versions ignore it.
        let predictBudget = max(request.maxOutputTokens * 8, 2048)
        let body: [String: Any] = [
            "model": model,
            "stream": false,
            "think": false,
            "messages": [
                ["role": "system", "content": request.systemPrompt],
                ["role": "user", "content": request.userPrompt],
            ],
            "options": [
                "temperature": request.temperature,
                "num_predict": predictBudget,
            ],
        ]
        urlReq.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: urlReq)
        guard let http = response as? HTTPURLResponse else {
            throw LLMError.providerUnavailable
        }
        let bodyStr = String(data: data, encoding: .utf8) ?? ""
        print("[Tally] OllamaProvider raw response (status \(http.statusCode), \(data.count) bytes):")
        print(bodyStr.prefix(800))
        guard (200..<300).contains(http.statusCode) else {
            throw LLMError.http(status: http.statusCode, body: bodyStr)
        }

        struct Message: Decodable {
            let content: String
            let thinking: String?
        }
        struct OllamaResponse: Decodable {
            let model: String
            let message: Message
            let done_reason: String?
        }
        let decoded: OllamaResponse
        do {
            decoded = try JSONDecoder().decode(OllamaResponse.self, from: data)
        } catch {
            throw LLMError.decoding("ollama schema mismatch: \(error)")
        }
        // If content is empty but thinking contains text (the model ran out
        // of tokens mid-reasoning), try to recover a JSON array from the
        // thinking trace. Better than empty.
        var text = decoded.message.content
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           let thinking = decoded.message.thinking,
           let extracted = Self.extractJSONArray(from: thinking) {
            text = extracted
        }
        if decoded.done_reason == "length" {
            print("[Tally] OllamaProvider: response truncated (done_reason=length); consider increasing num_predict")
        }
        return LLMResponse(
            providerID: providerID,
            modelID: decoded.model,
            rawText: text
        )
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
