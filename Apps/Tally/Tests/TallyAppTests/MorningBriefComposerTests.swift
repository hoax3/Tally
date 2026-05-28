import Testing
import Foundation
import TallyKit
import TallyStore
import TallyTesting
import SuggestionEngine
@testable import Tally

@Suite("MorningBriefComposer")
struct MorningBriefComposerTests {
    private var utc: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }

    private func dateUTC(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0) -> Date {
        var comps = DateComponents()
        comps.year = year; comps.month = month; comps.day = day; comps.hour = hour
        comps.timeZone = TimeZone(identifier: "UTC")
        return utc.date(from: comps)!
    }

    private func makeRepo() async throws -> TimeEntryRepository {
        let db = try Database.inMemory()
        try await Migrations.migrate(db)
        return TimeEntryRepository(database: db)
    }

    private func confirmed(hourStart: Date, description: String) -> TimeEntry {
        TimeEntry(
            id: UUID(),
            hourStart: hourStart,
            hourEnd: hourStart.addingTimeInterval(3600),
            description: description,
            status: .confirmed,
            source: .userTyped,
            billable: true,
            projectRef: nil,
            createdAt: hourStart,
            updatedAt: hourStart
        )
    }

    private func skipped(hourStart: Date) -> TimeEntry {
        TimeEntry(
            id: UUID(),
            hourStart: hourStart,
            hourEnd: hourStart.addingTimeInterval(3600),
            description: "(skipped)",
            status: .skipped,
            source: .userTyped,
            billable: true,
            projectRef: nil,
            createdAt: hourStart,
            updatedAt: hourStart
        )
    }

    @Test("yesterday block summarizes confirmed + skipped counts from the prior workday")
    func yesterdayBlockSummarizes() async throws {
        let repo = try await makeRepo()
        // Today = Wed 2026-05-06. Prior workday = Tue 2026-05-05.
        let yesterday = dateUTC(2026, 5, 5)
        try await repo.upsert(confirmed(hourStart: yesterday.addingTimeInterval(9 * 3600), description: "PR review"))
        try await repo.upsert(confirmed(hourStart: yesterday.addingTimeInterval(10 * 3600), description: "Bug triage"))
        try await repo.upsert(skipped(hourStart: yesterday.addingTimeInterval(11 * 3600)))

        let composer = MorningBriefComposer(
            repository: repo,
            calendarObserver: nil,
            suggestionEngine: nil
        )
        let model = await composer.compose(
            referenceDay: dateUTC(2026, 5, 6),
            blocks: [.yesterday],
            workdayWeekdays: Set([2, 3, 4, 5, 6]),
            calendar: utc
        )
        let y = try #require(model.yesterday)
        #expect(y.confirmedCount == 2)
        #expect(y.skippedCount == 1)
        #expect(y.totalHours == 2.0)
        #expect(y.topEntries.count == 2)
        #expect(model.agenda == nil)
        #expect(model.focus == nil)
    }

    @Test("yesterday block is nil when prior workday has no entries")
    func yesterdayBlockNilWhenEmpty() async throws {
        let repo = try await makeRepo()
        let composer = MorningBriefComposer(
            repository: repo,
            calendarObserver: nil,
            suggestionEngine: nil
        )
        let model = await composer.compose(
            referenceDay: dateUTC(2026, 5, 6),
            blocks: [.yesterday],
            workdayWeekdays: Set([2, 3, 4, 5, 6]),
            calendar: utc
        )
        #expect(model.yesterday == nil)
        #expect(model.isEmpty)
    }

    @Test("focus block populates from LLM bullets")
    func focusBlockFromLLM() async throws {
        let repo = try await makeRepo()
        let mock = MockLLMProvider(providerID: "test-llm")
        await mock.enqueue(.success(LLMResponse(
            providerID: "test-llm",
            modelID: "m1",
            rawText: #"["Ship Phase 3A", "Review Harvest sink follow-ups", "Lunch walk"]"#
        )))
        let engine = SuggestionEngine(provider: mock)
        let composer = MorningBriefComposer(
            repository: repo,
            calendarObserver: nil,
            suggestionEngine: engine
        )
        let model = await composer.compose(
            referenceDay: dateUTC(2026, 5, 6),
            blocks: [.focus],
            workdayWeekdays: Set([2, 3, 4, 5, 6]),
            calendar: utc
        )
        let focus = try #require(model.focus)
        #expect(focus.bullets == ["Ship Phase 3A", "Review Harvest sink follow-ups", "Lunch walk"])
        #expect(focus.providerID == "test-llm")
    }

    @Test("focus block is nil when LLM call fails")
    func focusBlockNilOnFailure() async throws {
        let repo = try await makeRepo()
        let mock = MockLLMProvider(providerID: "test-llm")
        await mock.enqueue(.failure(.providerUnavailable))
        let engine = SuggestionEngine(provider: mock)
        let composer = MorningBriefComposer(
            repository: repo,
            calendarObserver: nil,
            suggestionEngine: engine
        )
        let model = await composer.compose(
            referenceDay: dateUTC(2026, 5, 6),
            blocks: [.focus],
            workdayWeekdays: Set([2, 3, 4, 5, 6]),
            calendar: utc
        )
        #expect(model.focus == nil)
    }

    @Test("focus block tolerates code-fenced LLM output")
    func focusBlockStripsCodeFences() async throws {
        let repo = try await makeRepo()
        let mock = MockLLMProvider(providerID: "fenced-llm")
        let fenced = "```json\n[\"A\", \"B\"]\n```"
        await mock.enqueue(.success(LLMResponse(
            providerID: "fenced-llm",
            modelID: "m1",
            rawText: fenced
        )))
        let engine = SuggestionEngine(provider: mock)
        let composer = MorningBriefComposer(
            repository: repo,
            calendarObserver: nil,
            suggestionEngine: engine
        )
        let model = await composer.compose(
            referenceDay: dateUTC(2026, 5, 6),
            blocks: [.focus],
            workdayWeekdays: Set([2, 3, 4, 5, 6]),
            calendar: utc
        )
        let focus = try #require(model.focus)
        #expect(focus.bullets == ["A", "B"])
    }

    @Test("only requested blocks are populated")
    func blockSelectionFiltersOutput() async throws {
        let repo = try await makeRepo()
        let yesterday = dateUTC(2026, 5, 5)
        try await repo.upsert(confirmed(hourStart: yesterday.addingTimeInterval(9 * 3600), description: "X"))
        let mock = MockLLMProvider(providerID: "test-llm")
        await mock.enqueue(.success(LLMResponse(
            providerID: "test-llm", modelID: "m1", rawText: #"["one"]"#
        )))
        let engine = SuggestionEngine(provider: mock)
        let composer = MorningBriefComposer(
            repository: repo,
            calendarObserver: nil,
            suggestionEngine: engine
        )
        let model = await composer.compose(
            referenceDay: dateUTC(2026, 5, 6),
            blocks: [.yesterday],  // focus + agenda excluded
            workdayWeekdays: Set([2, 3, 4, 5, 6]),
            calendar: utc
        )
        #expect(model.yesterday != nil)
        #expect(model.focus == nil)
        #expect(model.agenda == nil)
    }

    @Test("day label reflects reference day")
    func dayLabelReflectsReferenceDay() async {
        let repo = try! await makeRepo()
        let composer = MorningBriefComposer(
            repository: repo,
            calendarObserver: nil,
            suggestionEngine: nil
        )
        let model = await composer.compose(
            referenceDay: dateUTC(2026, 5, 27),
            blocks: [],
            workdayWeekdays: Set([2, 3, 4, 5, 6]),
            calendar: utc
        )
        #expect(model.dayLabel.contains("May 27"))
    }
}
