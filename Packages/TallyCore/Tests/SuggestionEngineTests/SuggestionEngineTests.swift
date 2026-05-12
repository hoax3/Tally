import Testing
import Foundation
import TallyKit
import TallyTesting
@testable import SuggestionEngine

@Suite("SuggestionEngine")
struct SuggestionEngineTests {
    @Test("suggest returns ranked suggestions parsed from JSON array")
    func suggestReturnsRanked() async throws {
        let mock = MockLLMProvider(providerID: "mock")
        await mock.enqueue(.success(LLMResponse(
            providerID: "mock",
            modelID: "mock-1",
            rawText: #"["PR review on acme/web", "Design sync with Maya", "Q2 planning"]"#
        )))

        let engine = SuggestionEngine(provider: mock)
        let suggestions = try await engine.suggest(
            window: Fixtures.contextWindow(),
            count: 3,
            style: .terse
        )

        #expect(suggestions.count == 3)
        #expect(suggestions[0].text == "PR review on acme/web")
        #expect(suggestions[0].rank == 1)
        #expect(suggestions[2].rank == 3)
        #expect(suggestions.allSatisfy { $0.providerID == "mock" })
    }

    @Test("suggest tolerates surrounding whitespace and code fences")
    func suggestStripsCodeFences() async throws {
        let mock = MockLLMProvider(providerID: "mock")
        await mock.enqueue(.success(LLMResponse(
            providerID: "mock",
            modelID: "mock-1",
            rawText: """
            ```json
            ["A", "B"]
            ```
            """
        )))
        let engine = SuggestionEngine(provider: mock)
        let s = try await engine.suggest(window: Fixtures.contextWindow(), count: 2, style: .terse)
        #expect(s.map(\.text) == ["A", "B"])
    }

    @Test("suggest throws decoding error on non-JSON output")
    func suggestThrowsOnNonJSON() async throws {
        let mock = MockLLMProvider(providerID: "mock")
        await mock.enqueue(.success(LLMResponse(
            providerID: "mock",
            modelID: "mock-1",
            rawText: "I'm sorry, I cannot help with that."
        )))
        let engine = SuggestionEngine(provider: mock)
        do {
            _ = try await engine.suggest(window: Fixtures.contextWindow(), count: 3, style: .terse)
            Issue.record("expected throw")
        } catch let err as LLMError {
            if case .decoding = err { /* ok */ } else { Issue.record("wrong error: \(err)") }
        }
    }

    @Test("suggest returns empty array when LLM returns []")
    func suggestEmptyArrayResultsInEmpty() async throws {
        let mock = MockLLMProvider(providerID: "mock")
        await mock.enqueue(.success(LLMResponse(
            providerID: "mock",
            modelID: "mock-1",
            rawText: "[]"
        )))
        let engine = SuggestionEngine(provider: mock)
        let s = try await engine.suggest(window: Fixtures.contextWindow(), count: 3, style: .terse)
        #expect(s.isEmpty)
    }

    @Test("suggest tries providers in order until one succeeds")
    func suggestTriesProvidersInOrder() async throws {
        let primary = MockLLMProvider(providerID: "primary")
        await primary.enqueue(.failure(.providerUnavailable))
        let secondary = MockLLMProvider(providerID: "secondary")
        await secondary.enqueue(.success(LLMResponse(
            providerID: "secondary",
            modelID: "s-1",
            rawText: #"["fallback"]"#
        )))

        let engine = SuggestionEngine(providers: [primary, secondary])
        let s = try await engine.suggest(window: Fixtures.contextWindow(), count: 1, style: .terse)
        #expect(s.first?.text == "fallback")
        #expect(s.first?.providerID == "secondary")
    }

    @Test("suggest throws last error if all providers fail")
    func suggestPropagatesLastError() async throws {
        let p1 = MockLLMProvider(providerID: "p1")
        await p1.enqueue(.failure(.providerUnavailable))
        let p2 = MockLLMProvider(providerID: "p2")
        await p2.enqueue(.failure(.missingCredentials))

        let engine = SuggestionEngine(providers: [p1, p2])
        do {
            _ = try await engine.suggest(window: Fixtures.contextWindow(), count: 1, style: .terse)
            Issue.record("expected throw")
        } catch let err as LLMError {
            #expect(err == .missingCredentials)
        } catch {
            Issue.record("wrong error: \(error)")
        }
    }
}
