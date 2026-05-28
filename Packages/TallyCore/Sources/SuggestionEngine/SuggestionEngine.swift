import Foundation
import OSLog
import TallyKit

public struct SuggestionEngine: Sendable {
    private static let log = Logger(subsystem: "ai.tally.app", category: "SuggestionEngine")

    private let providers: [any LLMProvider]

    public init(provider: any LLMProvider) {
        self.providers = [provider]
    }

    public init(providers: [any LLMProvider]) {
        precondition(!providers.isEmpty, "SuggestionEngine requires at least one provider")
        self.providers = providers
    }

    /// One-shot raw completion through the provider chain. Returns the first
    /// successful provider's raw text and id, recording the call to
    /// `LastLLMCallStore` so the privacy panel reflects it. Used by callers
    /// that need to parse a non-suggestion response shape (e.g. the morning
    /// brief focus block, which returns a JSON array of short bullets).
    public func completeRaw(request: LLMRequest) async throws -> (text: String, providerID: String) {
        var lastError: Error = LLMError.providerUnavailable
        for provider in providers {
            do {
                let response = try await provider.complete(request)
                await LastLLMCallStore.shared.record(request: request, response: response)
                return (response.rawText, response.providerID)
            } catch {
                lastError = error
                continue
            }
        }
        throw lastError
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
                Self.log.debug("trying provider \(provider.providerID, privacy: .public)")
                print("[Tally] SuggestionEngine: trying provider \(provider.providerID)")
                let response = try await provider.complete(request)
                await LastLLMCallStore.shared.record(request: request, response: response)
                let preview = response.rawText.prefix(300)
                Self.log.info("provider \(response.providerID, privacy: .public) returned \(response.rawText.count) chars; preview = \(preview, privacy: .public)")
                print("[Tally] SuggestionEngine: \(response.providerID) returned \(response.rawText.count) chars: \(preview)")
                return try Self.parse(response: response)
            } catch {
                Self.log.error("provider \(provider.providerID, privacy: .public) failed: \(String(describing: error), privacy: .public)")
                print("[Tally] SuggestionEngine: provider \(provider.providerID) failed: \(error)")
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
        // Drop empty/whitespace-only entries, then re-rank from 1.
        let nonEmpty = strings
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return nonEmpty.enumerated().map { idx, text in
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
