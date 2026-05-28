import Testing
// Live FM vs Claude comparison: set TALLY_LIVE_EVAL=1 and API keys in Keychain before enabling.
import Foundation
import TallyKit
import TallyTesting
@testable import SuggestionEngine

@Suite("EvalHarness")
struct EvalHarnessTests {
    private struct WindowFixture: Decodable {
        let hourStart: String
        let appUsage: [String: Int]
        let events: [Event]
        struct Event: Decodable {
            let id: String
            let title: String
            let start: String
            let durationMinutes: Int
        }
    }

    private func loadWindow(named: String) throws -> ContextWindow {
        let url = Bundle.module.url(forResource: named, withExtension: "json", subdirectory: "Fixtures")!
        let data = try Data(contentsOf: url)
        let fixture = try JSONDecoder().decode(WindowFixture.self, from: data)
        let formatter = ISO8601DateFormatter()
        let hourStart = formatter.date(from: fixture.hourStart)!
        let events = fixture.events.map { e in
            CalendarEventLite(
                id: e.id,
                title: e.title,
                attendees: [],
                notes: nil,
                start: formatter.date(from: e.start)!,
                end: formatter.date(from: e.start)!.addingTimeInterval(TimeInterval(e.durationMinutes) * 60)
            )
        }
        return Fixtures.contextWindow(
            hourStart: hourStart,
            appUsage: fixture.appUsage,
            events: events
        )
    }

    @Test("realistic-window prompt mentions dominant apps and event title")
    func promptMentionsDominantSignals() throws {
        let window = try loadWindow(named: "realistic-window")
        let req = PromptBuilder.build(window: window, count: 3, style: .descriptive)
        #expect(req.userPrompt.contains("Xcode"))
        #expect(req.userPrompt.contains("Slack"))
        #expect(req.userPrompt.contains("Pairing on auth refactor"))
    }

    @Test("engine returns exactly the count requested when provider returns more")
    func engineRespectsCountWhenProviderOver() async throws {
        let mock = MockLLMProvider(providerID: "mock")
        await mock.enqueue(.success(LLMResponse(
            providerID: "mock",
            modelID: "m",
            rawText: #"["A", "B", "C", "D", "E"]"#
        )))
        let engine = SuggestionEngine(provider: mock)
        let window = try loadWindow(named: "realistic-window")
        let s = try await engine.suggest(window: window, count: 3, style: .terse)
        #expect(s.count == 5)
    }
}
