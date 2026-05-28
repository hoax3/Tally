import Testing
import Foundation
import TallyKit
import TallyTesting
@testable import SuggestionEngine

@Suite("PromptBuilder")
struct PromptBuilderTests {
    @Test("user prompt mentions hour range")
    func userPromptMentionsHourRange() {
        let h0 = Fixtures.hourStart()
        let window = Fixtures.contextWindow(hourStart: h0)
        let req = PromptBuilder.build(window: window, count: 3, style: .terse)
        #expect(req.userPrompt.contains("Hour"))
    }

    @Test("user prompt includes top apps from breakdown")
    func userPromptIncludesTopApps() {
        let window = Fixtures.contextWindow(
            appUsage: ["Xcode": 40, "Slack": 20]
        )
        let req = PromptBuilder.build(window: window, count: 3, style: .terse)
        #expect(req.userPrompt.contains("Xcode"))
        #expect(req.userPrompt.contains("Slack"))
    }

    @Test("user prompt includes calendar event titles when present")
    func userPromptIncludesCalendarEvents() {
        let window = Fixtures.contextWindow(
            events: [Fixtures.calendarEvent(title: "Design sync")]
        )
        let req = PromptBuilder.build(window: window, count: 3, style: .descriptive)
        #expect(req.userPrompt.contains("Design sync"))
    }

    @Test("system prompt asks for N suggestions in JSON-array format")
    func systemPromptDescribesFormat() {
        let req = PromptBuilder.build(
            window: Fixtures.contextWindow(),
            count: 2,
            style: .terse
        )
        #expect(req.systemPrompt.contains("2"))
        #expect(req.systemPrompt.contains("JSON"))
    }

    @Test("user prompt uses human hour range not ISO8601 instants")
    func userPromptUsesHumanHourRange() {
        let window = Fixtures.contextWindow(
            appUsage: ["Xcode": 40, "Slack": 20]
        )
        let req = PromptBuilder.build(window: window, count: 3, style: .terse)
        #expect(req.userPrompt.hasPrefix("Hour:"))
        #expect(
            req.userPrompt.range(of: #"T\d{2}:\d{2}:\d{2}"#, options: .regularExpression) == nil
        )
    }

    @Test("user prompt formats app minutes without parentheses")
    func userPromptFormatsAppMinutesWithoutParentheses() {
        let window = Fixtures.contextWindow(
            appUsage: ["Xcode": 40, "Slack": 20]
        )
        let req = PromptBuilder.build(window: window, count: 3, style: .terse)
        #expect(req.userPrompt.contains("Xcode, 40 min"))
        #expect(req.userPrompt.contains("Slack, 20 min"))
        #expect(!req.userPrompt.contains("(40 min)"))
        #expect(!req.userPrompt.contains("(20 min)"))
    }
}
