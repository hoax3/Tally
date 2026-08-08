import Foundation
import Observation
import TallyKit
import TallyStore

@Observable
@MainActor
public final class HistoryViewModel {
    public private(set) var entries: [TimeEntry] = []
    public private(set) var billableTotalHours: Double = 0
    /// Mon–Sun billable hours for the current calendar week (always 7 bars).
    public private(set) var weekDayBars: [WeekDayBar] = []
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
        await refreshWeekChart()
    }

    public func loadThisWeek() async {
        isLoading = true
        defer { isLoading = false }
        let range = currentWeekRange()
        do {
            entries = try await repository.fetch(in: range)
        } catch {
            entries = []
        }
        recomputeTotal()
        recomputeWeekChart(from: entries, weekStart: range.lowerBound)
    }

    private func refreshWeekChart() async {
        let range = currentWeekRange()
        do {
            let weekEntries = try await repository.fetch(in: range)
            recomputeWeekChart(from: weekEntries, weekStart: range.lowerBound)
        } catch {
            recomputeWeekChart(from: [], weekStart: range.lowerBound)
        }
    }

    /// Monday-start week range: `[weekStart, weekEnd)`.
    private func currentWeekRange() -> Range<Date> {
        let now = clock.now()
        let weekday = calendar.component(.weekday, from: now)
        let daysBack = (weekday + 5) % 7
        let weekStart = calendar.startOfDay(
            for: calendar.date(byAdding: .day, value: -daysBack, to: now) ?? now
        )
        let weekEnd = calendar.date(byAdding: .day, value: 7, to: weekStart) ?? weekStart
        return weekStart..<weekEnd
    }

    private func recomputeTotal() {
        billableTotalHours = Self.billableHours(in: entries)
    }

    private func recomputeWeekChart(from weekEntries: [TimeEntry], weekStart: Date) {
        let todayStart = calendar.startOfDay(for: clock.now())
        let labelFormatter = DateFormatter()
        labelFormatter.dateFormat = "EEEEE" // single letter M T W…
        labelFormatter.locale = Locale(identifier: "en_US_POSIX")

        let byDay = Dictionary(grouping: weekEntries) { calendar.startOfDay(for: $0.hourStart) }
        weekDayBars = (0..<7).compactMap { offset -> WeekDayBar? in
            guard let day = calendar.date(byAdding: .day, value: offset, to: weekStart) else {
                return nil
            }
            let dayEntries = byDay[day] ?? []
            return WeekDayBar(
                id: day,
                label: labelFormatter.string(from: day),
                hours: Self.billableHours(in: dayEntries),
                isToday: day == todayStart
            )
        }
    }

    private static func billableHours(in entries: [TimeEntry]) -> Double {
        entries
            .filter(\.billable)
            .reduce(0.0) { $0 + $1.hourEnd.timeIntervalSince($1.hourStart) / 3600 }
    }

    public struct WeekDayBar: Identifiable, Equatable, Sendable {
        public let id: Date
        public let label: String
        public let hours: Double
        public let isToday: Bool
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

    /// Average billable hours per day that has at least one billable hour (for chart subtitle).
    public var averageBillableHoursPerLoggedDay: Double? {
        let daysWithHours = weekDayBars.filter { $0.hours > 0 }
        guard !daysWithHours.isEmpty else { return nil }
        let sum = daysWithHours.reduce(0.0) { $0 + $1.hours }
        return sum / Double(daysWithHours.count)
    }
}
