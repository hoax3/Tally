import Foundation
import TallyKit

public struct SuggestionEngine: Sendable {
    private let providers: [any LLMProvider]

    public init(provider: any LLMProvider) {
        self.providers = [provider]
    }

    public init(providers: [any LLMProvider]) {
        precondition(!providers.isEmpty, "SuggestionEngine requires at least one provider")
        self.providers = providers
    }

    public func suggest(
        window: ContextWindow,
        count: Int,
        style: PromptStyle,
        includeWindowTitles: Bool = false,
        includeCalendarTitles: Bool = true
    ) async throws -> [Suggestion] {
        let request = PromptBuilder.build(
            window: window,
            count: count,
            style: style,
            includeWindowTitles: includeWindowTitles,
            includeCalendarTitles: includeCalendarTitles
        )
        var lastError: Error = LLMError.providerUnavailable
        for provider in providers {
            do {
                let response = try await provider.complete(request)
                return try Self.parse(response: response)
            } catch {
                lastError = error
                continue
            }
        }
        throw lastError
    }

    static func parse(response: LLMResponse) throws -> [Suggestion] {
        let cleaned = stripCodeFences(response.rawText.trimmingCharacters(in: .whitespacesAndNewlines))
        guard let data = cleaned.data(using: .utf8) else {
            throw LLMError.decoding("non-utf8 output")
        }
        let strings: [String]
        do {
            strings = try JSONDecoder().decode([String].self, from: data)
        } catch {
            throw LLMError.decoding("expected JSON array of strings, got: \(cleaned.prefix(200))")
        }
        return strings.enumerated().map { idx, text in
            Suggestion(
                text: text,
                rank: idx + 1,
                providerID: response.providerID,
                rationale: nil
            )
        }
    }

    private static func stripCodeFences(_ s: String) -> String {
        var trimmed = s
        if trimmed.hasPrefix("```") {
            if let firstNewline = trimmed.firstIndex(of: "\n") {
                trimmed = String(trimmed[trimmed.index(after: firstNewline)...])
            }
        }
        if trimmed.hasSuffix("```") {
            trimmed = String(trimmed.dropLast(3))
        }
        return trimmed.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
