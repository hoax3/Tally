import Testing
import Foundation
@testable import SuggestionEngine
@testable import TallyKit

@Suite("MorningBriefFocusPrompt")
struct MorningBriefFocusPromptTests {
    @Test("system prompt requests JSON array of N bullets")
    func systemPromptShape() {
        let req = MorningBriefFocusPrompt.build(
            yesterdayEntries: [],
            todaysAgenda: [],
            bulletCount: 2
        )
        #expect(req.systemPrompt.contains("array of 2 strings"))
        #expect(req.systemPrompt.contains("STRICT JSON"))
    }

    @Test("user prompt embeds yesterday entries and agenda titles")
    func userPromptContent() {
        let now = Date()
        let entry = TimeEntry(
            id: UUID(),
            hourStart: now.addingTimeInterval(-3600),
            hourEnd: now,
            description: "PR review · acme",
            status: .confirmed,
            source: .userTyped,
            billable: true,
            projectRef: nil,
            createdAt: now,
            updatedAt: now
        )
        let agenda = MorningBriefModel.AgendaItem(
            id: "evt1",
            title: "Sprint planning",
            start: now,
            end: now.addingTimeInterval(1800)
        )
        let req = MorningBriefFocusPrompt.build(
            yesterdayEntries: [entry],
            todaysAgenda: [agenda]
        )
        #expect(req.userPrompt.contains("PR review · acme"))
        #expect(req.userPrompt.contains("Sprint planning"))
    }

    @Test("empty inputs render placeholder sections")
    func emptyInputs() {
        let req = MorningBriefFocusPrompt.build(yesterdayEntries: [], todaysAgenda: [])
        #expect(req.userPrompt.contains("(none recorded)"))
        #expect(req.userPrompt.contains("(empty calendar)"))
    }

    @Test("blank entry description renders as (blank)")
    func blankDescriptionMarker() {
        let now = Date()
        let entry = TimeEntry(
            id: UUID(),
            hourStart: now.addingTimeInterval(-3600),
            hourEnd: now,
            description: "",
            status: .confirmed,
            source: .userTyped,
            billable: true,
            projectRef: nil,
            createdAt: now,
            updatedAt: now
        )
        let req = MorningBriefFocusPrompt.build(yesterdayEntries: [entry], todaysAgenda: [])
        #expect(req.userPrompt.contains("(blank)"))
    }

    @Test("temperature and max tokens are tuned for short bullets")
    func tuningParameters() {
        let req = MorningBriefFocusPrompt.build(yesterdayEntries: [], todaysAgenda: [])
        #expect(req.maxOutputTokens == 200)
        #expect(req.temperature == 0.4)
    }
}
