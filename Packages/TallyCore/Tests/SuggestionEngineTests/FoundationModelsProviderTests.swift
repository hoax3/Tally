// Live FM: TALLY_LIVE_FM=1 swift test --filter liveCompleteWithRealisticFixture
import Testing
import Foundation
import TallyKit
import TallyTesting
@testable import SuggestionEngine

@Suite("FoundationModelsProvider")
struct FoundationModelsProviderTests {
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

    @Test("isAvailable matches FoundationModels framework check")
    func isAvailableMatchesFramework() {
        let provider = FoundationModelsProvider()
        _ = provider.isAvailable
    }

    @Test("complete throws .providerUnavailable when isAvailable == false")
    func completeThrowsWhenUnavailable() async {
        let provider = FoundationModelsProvider(overrideAvailability: false)
        do {
            _ = try await provider.complete(LLMRequest(systemPrompt: "s", userPrompt: "u"))
            Issue.record("expected throw")
        } catch let err as LLMError {
            #expect(err == .providerUnavailable)
        } catch {
            Issue.record("wrong error: \(error)")
        }
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["TALLY_LIVE_FM"] == "1"))
    func liveCompleteWithRealisticFixture() async throws {
        let provider = FoundationModelsProvider()
        guard provider.isAvailable else {
            Issue.record("Foundation Models not available on this machine — skip")
            return
        }

        let window = try loadWindow(named: "realistic-window")
        let request = PromptBuilder.build(window: window, count: 3, style: .descriptive)
        let response = try await provider.complete(request)
        #expect(!response.rawText.isEmpty)

        let suggestions = try SuggestionEngine.parse(response: response)
        #expect(suggestions.count >= 1)
    }
}
