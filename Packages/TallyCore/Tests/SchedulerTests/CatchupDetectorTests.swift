import Testing
import Foundation
import TallyKit
@testable import Scheduler

@Suite("CatchupDetector")
struct CatchupDetectorTests {
    private var utc: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }

    private func dateUTC(year: Int, month: Int, day: Int, hour: Int, minute: Int = 0) -> Date {
        var comps = DateComponents()
        comps.year = year; comps.month = month; comps.day = day
        comps.hour = hour; comps.minute = minute
        comps.timeZone = TimeZone(identifier: "UTC")
        return utc.date(from: comps)!
    }

    private func wedAt(hour: Int) -> Date {
        // 2026-05-06 is a Wednesday (weekday 4).
        dateUTC(year: 2026, month: 5, day: 6, hour: hour)
    }

    private var weekdayWorkday: WorkdayWindow {
        WorkdayWindow(
            weekdays: Set([2, 3, 4, 5, 6]),  // Mon-Fri
            dayRange: .init(start: .init(hour: 9, minute: 0), end: .init(hour: 17, minute: 0)),
            lunch: .init(start: .init(hour: 12, minute: 0), end: .init(hour: 13, minute: 0))
        )
    }

    private func entry(at hour: Date) -> TimeEntry {
        TimeEntry(
            id: UUID(),
            hourStart: hour,
            hourEnd: hour.addingTimeInterval(3600),
            description: "x",
            status: .confirmed,
            source: .userTyped,
            billable: true,
            projectRef: nil,
            createdAt: hour,
            updatedAt: hour
        )
    }

    @Test("returns workday hours before `now` with no existing entries")
    func returnsUnrecordedWorkdayHours() {
        let now = wedAt(hour: 14)  // 2pm
        let missed = CatchupDetector.missedHours(
            now: now,
            workday: weekdayWorkday,
            cadence: .everyHour,
            existingEntries: [],
            calendar: utc
        )
        // Workday is 9-17 with 12-13 lunch. Hours strictly before 2pm that
        // fall inside the workday: 9, 10, 11, 13 (lunch hour 12 excluded).
        #expect(missed.count == 4)
        #expect(missed[0] == wedAt(hour: 9))
        #expect(missed[1] == wedAt(hour: 10))
        #expect(missed[2] == wedAt(hour: 11))
        #expect(missed[3] == wedAt(hour: 13))
    }

    @Test("excludes hours that already have entries")
    func excludesRecordedHours() {
        let now = wedAt(hour: 14)
        let recorded: [TimeEntry] = [
            entry(at: wedAt(hour: 10)),
            entry(at: wedAt(hour: 11)),
        ]
        let missed = CatchupDetector.missedHours(
            now: now,
            workday: weekdayWorkday,
            cadence: .everyHour,
            existingEntries: recorded,
            calendar: utc
        )
        #expect(missed == [wedAt(hour: 9), wedAt(hour: 13)])
    }

    @Test("excludes lunch and quiet hours")
    func excludesLunch() {
        let now = wedAt(hour: 16)  // 4pm
        let missed = CatchupDetector.missedHours(
            now: now,
            workday: weekdayWorkday,
            cadence: .everyHour,
            existingEntries: [],
            calendar: utc
        )
        // Workday hours before 4pm: 9, 10, 11, 13, 14, 15. (12 is lunch.)
        #expect(missed == [
            wedAt(hour: 9),
            wedAt(hour: 10),
            wedAt(hour: 11),
            wedAt(hour: 13),
            wedAt(hour: 14),
            wedAt(hour: 15),
        ])
    }

    @Test("returns empty when called before workday starts")
    func returnsEmptyBeforeWorkday() {
        let now = wedAt(hour: 8)  // 8am, before 9am start
        let missed = CatchupDetector.missedHours(
            now: now,
            workday: weekdayWorkday,
            cadence: .everyHour,
            existingEntries: [],
            calendar: utc
        )
        #expect(missed.isEmpty)
    }

    @Test("returns empty on weekend")
    func returnsEmptyOnWeekend() {
        // 2026-05-09 is a Saturday (weekday 7).
        let now = dateUTC(year: 2026, month: 5, day: 9, hour: 14)
        let missed = CatchupDetector.missedHours(
            now: now,
            workday: weekdayWorkday,
            cadence: .everyHour,
            existingEntries: [],
            calendar: utc
        )
        #expect(missed.isEmpty)
    }

    @Test("lookbackDays > 1 scans prior days")
    func lookbackScansPriorDays() {
        // Wed at 9am — yesterday (Tuesday) is also a workday and is fully past.
        let now = wedAt(hour: 9)
        let missed = CatchupDetector.missedHours(
            now: now,
            workday: weekdayWorkday,
            cadence: .everyHour,
            existingEntries: [],
            lookbackDays: 2,
            calendar: utc
        )
        // Tuesday workday hours: 9, 10, 11, 13, 14, 15, 16 = 7 hours
        // Wednesday: 9am is `now`, so nothing strictly before counts on Wed.
        #expect(missed.count == 7)
        let tuesday9am = dateUTC(year: 2026, month: 5, day: 5, hour: 9)
        #expect(missed.first == tuesday9am)
    }
}
