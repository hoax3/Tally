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

    @Test("weekDayBars returns seven Mon–Sun bars after loadThisWeek")
    @MainActor
    func weekDayBarsCount() async throws {
        let repo = try await makeStore()
        // Monday 2024-01-15 12:00 UTC-ish via fixed fixture day
        let monday = Fixtures.referenceInstant // assume fixture is mid-week; bars still 7
        let vm = HistoryViewModel(repository: repo, clock: FixedClock(now: monday))
        await vm.loadThisWeek()
        #expect(vm.weekDayBars.count == 7)
    }

    @Test("weekDayBars sums billable hours only and marks today")
    @MainActor
    func weekDayBarsBillableAndToday() async throws {
        let repo = try await makeStore()
        let calendar = Calendar(identifier: .gregorian)
        // Pick a known Wednesday so labels/order are stable.
        var comps = DateComponents()
        comps.year = 2024
        comps.month = 1
        comps.day = 17 // Wednesday
        comps.hour = 12
        let wednesday = calendar.date(from: comps)!

        var billable = Fixtures.timeEntry(hourStart: wednesday, description: "yes")
        billable.billable = true
        var nonBillable = Fixtures.timeEntry(
            hourStart: wednesday.addingTimeInterval(3600),
            description: "no"
        )
        nonBillable.billable = false
        try await repo.upsert(billable)
        try await repo.upsert(nonBillable)

        let vm = HistoryViewModel(
            repository: repo,
            clock: FixedClock(now: wednesday),
            calendar: calendar
        )
        await vm.loadThisWeek()
        #expect(vm.weekDayBars.count == 7)
        let todayBars = vm.weekDayBars.filter(\.isToday)
        #expect(todayBars.count == 1)
        #expect(todayBars[0].hours == 1.0)
        #expect(vm.weekDayBars.map(\.hours).reduce(0, +) == 1.0)
    }

    @Test("loadToday still populates weekDayBars for the chart")
    @MainActor
    func loadTodayPopulatesChart() async throws {
        let repo = try await makeStore()
        let today = Fixtures.referenceInstant
        try await repo.upsert(Fixtures.timeEntry(hourStart: today, description: "today"))
        let vm = HistoryViewModel(repository: repo, clock: FixedClock(now: today))
        await vm.loadToday()
        #expect(vm.weekDayBars.count == 7)
    }
}
