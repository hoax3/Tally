import Testing
import Foundation
import TallyKit
import TallyStore
import TallyTesting
@testable import Tally

@Suite("HistoryViewModel")
struct HistoryViewModelTests {
    private func makeStore() async throws -> TimeEntryRepository {
        let db = try Database.inMemory()
        try await Migrations.migrate(db)
        return TimeEntryRepository(database: db)
    }

    @Test("loadToday filters to the current day's entries")
    @MainActor
    func loadTodayFilters() async throws {
        let repo = try await makeStore()
        let today = Fixtures.referenceInstant
        let yesterday = today.addingTimeInterval(-86_400)
        try await repo.upsert(Fixtures.timeEntry(hourStart: today, description: "today"))
        try await repo.upsert(Fixtures.timeEntry(hourStart: yesterday, description: "yesterday"))

        let vm = HistoryViewModel(repository: repo, clock: FixedClock(now: today))
        await vm.loadToday()
        #expect(vm.entries.map(\.description) == ["today"])
    }

    @Test("groupedByDay returns entries clustered by calendar day in chronological order")
    @MainActor
    func groupedByDayClusters() async throws {
        let repo = try await makeStore()
        let day1 = Fixtures.referenceInstant
        let day2 = day1.addingTimeInterval(86_400)
        try await repo.upsert(Fixtures.timeEntry(hourStart: day2, description: "day2"))
        try await repo.upsert(Fixtures.timeEntry(hourStart: day1, description: "day1-a"))
        try await repo.upsert(Fixtures.timeEntry(hourStart: day1.addingTimeInterval(3600), description: "day1-b"))

        let vm = HistoryViewModel(repository: repo, clock: FixedClock(now: day2))
        await vm.loadThisWeek()
        let groups = vm.groupedByDay
        #expect(groups.count == 2)
        #expect(groups[0].entries.map(\.description) == ["day1-a", "day1-b"])
        #expect(groups[1].entries.map(\.description) == ["day2"])
    }

    @Test("billableTotalHours sums billable entries only")
    @MainActor
    func totalHoursSums() async throws {
        let repo = try await makeStore()
        let today = Fixtures.referenceInstant
        var billable = Fixtures.timeEntry(hourStart: today, description: "yes")
        billable.billable = true
        var nonBillable = Fixtures.timeEntry(hourStart: today.addingTimeInterval(3600), description: "no")
        nonBillable.billable = false
        try await repo.upsert(billable)
        try await repo.upsert(nonBillable)

        let vm = HistoryViewModel(repository: repo, clock: FixedClock(now: today))
        await vm.loadToday()
        #expect(vm.billableTotalHours == 1.0)
    }
}
