import Foundation
import Observation
import TallyKit
import TallyStore

@Observable
@MainActor
public final class HistoryViewModel {
    public private(set) var entries: [TimeEntry] = []
    public private(set) var billableTotalHours: Double = 0
    public private(set) var isLoading: Bool = false

    private let repository: TimeEntryRepository
    private let clock: any Clock
    private let calendar: Calendar

    public init(
        repository: TimeEntryRepository,
        clock: any Clock = SystemClock(),
        calendar: Calendar = .current
    ) {
        self.repository = repository
        self.clock = clock
        self.calendar = calendar
    }

    public func loadToday() async {
        isLoading = true
        defer { isLoading = false }
        let startOfDay = calendar.startOfDay(for: clock.now())
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? startOfDay
        do {
            entries = try await repository.fetch(in: startOfDay..<endOfDay)
        } catch {
            entries = []
        }
        recomputeTotal()
    }

    public func loadThisWeek() async {
        isLoading = true
        defer { isLoading = false }
        let now = clock.now()
        let weekday = calendar.component(.weekday, from: now)
        let daysBack = (weekday + 5) % 7
        let weekStart = calendar.startOfDay(
            for: calendar.date(byAdding: .day, value: -daysBack, to: now) ?? now
        )
        let weekEnd = calendar.date(byAdding: .day, value: 7, to: weekStart) ?? weekStart
        do {
            entries = try await repository.fetch(in: weekStart..<weekEnd)
        } catch {
            entries = []
        }
        recomputeTotal()
    }

    private func recomputeTotal() {
        billableTotalHours = entries
            .filter { $0.billable }
            .reduce(0.0) { $0 + $1.hourEnd.timeIntervalSince($1.hourStart) / 3600 }
    }

    public struct DayGroup: Identifiable {
        public let id: Date
        public let day: Date
        public let entries: [TimeEntry]
        public var billableHours: Double {
            entries
                .filter { $0.billable }
                .reduce(0.0) { $0 + $1.hourEnd.timeIntervalSince($1.hourStart) / 3600 }
        }
    }

    public func updateEntry(_ entry: TimeEntry) async throws {
        try await repository.upsert(entry)
    }

    public var groupedByDay: [DayGroup] {
        let groups = Dictionary(grouping: entries, by: { calendar.startOfDay(for: $0.hourStart) })
        return groups
            .map { day, list in
                DayGroup(id: day, day: day, entries: list.sorted { $0.hourStart < $1.hourStart })
            }
            .sorted { $0.day < $1.day }
    }
}
