import Foundation
import TallyKit

/// Identifies workday hours that have passed without a recorded entry — the
/// "missed check-ins" we want to prompt the user to fill in.
public enum CatchupDetector {
    /// Returns the hour-start instants strictly before `now` that fall within
    /// the workday window and have no entry in `existingEntries`.
    ///
    /// - Parameters:
    ///   - now: current time (the upper exclusive bound for the search).
    ///   - workday: workday window definition (weekdays, hours, lunch, quiet).
    ///   - cadence: how often check-ins fire (typically every hour).
    ///   - existingEntries: entries already saved for the day(s) under consideration.
    ///     Compared by `hourStart` (each entry already covers one cadence boundary).
    ///   - lookbackDays: how far back to search. 1 = today only (default).
    ///   - calendar: calendar to use for weekday + start-of-day calculations.
    public static func missedHours(
        now: Date,
        workday: WorkdayWindow,
        cadence: CheckInCadence,
        existingEntries: [TimeEntry],
        lookbackDays: Int = 1,
        calendar: Calendar = .current
    ) -> [Date] {
        precondition(lookbackDays >= 1, "lookbackDays must be >= 1")
        let interval = cadence.interval
        let searchStart = calendar.startOfDay(
            for: now.addingTimeInterval(-Double(lookbackDays - 1) * 86_400)
        )
        let existing = Set(existingEntries.map { $0.hourStart })
        var missed: [Date] = []
        var candidate = searchStart
        while candidate < now {
            if workday.contains(candidate, calendar: calendar), !existing.contains(candidate) {
                missed.append(candidate)
            }
            candidate = candidate.addingTimeInterval(interval)
        }
        return missed
    }
}
