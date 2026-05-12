import Testing
import Foundation
@testable import Scheduler

@Suite("WorkdayWindow")
struct WorkdayWindowTests {
    private var weekdayCalendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }

    private func dateUTC(year: Int, month: Int, day: Int, hour: Int, minute: Int = 0) -> Date {
        var comps = DateComponents()
        comps.year = year; comps.month = month; comps.day = day
        comps.hour = hour; comps.minute = minute
        comps.timeZone = TimeZone(identifier: "UTC")
        return weekdayCalendar.date(from: comps)!
    }

    @Test("contains returns true for a workday hour within the day range")
    func containsTrueInWorkdayHour() {
        let window = WorkdayWindow(
            weekdays: Set([2, 3, 4, 5, 6]),  // Mon-Fri
            dayRange: .init(start: .init(hour: 9, minute: 0), end: .init(hour: 17, minute: 0))
        )
        // 2026-05-06 is a Wednesday (weekday 4) at 14:00 UTC
        let date = dateUTC(year: 2026, month: 5, day: 6, hour: 14)
        #expect(window.contains(date, calendar: weekdayCalendar))
    }

    @Test("contains returns false outside the day range")
    func containsFalseOutsideDayRange() {
        let window = WorkdayWindow(
            weekdays: Set([2, 3, 4, 5, 6]),
            dayRange: .init(start: .init(hour: 9, minute: 0), end: .init(hour: 17, minute: 0))
        )
        let early = dateUTC(year: 2026, month: 5, day: 6, hour: 7)
        let late = dateUTC(year: 2026, month: 5, day: 6, hour: 19)
        #expect(window.contains(early, calendar: weekdayCalendar) == false)
        #expect(window.contains(late, calendar: weekdayCalendar) == false)
    }

    @Test("contains returns false on a non-workday")
    func containsFalseOnWeekend() {
        let window = WorkdayWindow(
            weekdays: Set([2, 3, 4, 5, 6]),
            dayRange: .init(start: .init(hour: 9, minute: 0), end: .init(hour: 17, minute: 0))
        )
        let saturday = dateUTC(year: 2026, month: 5, day: 9, hour: 14)  // 2026-05-09 is Saturday
        #expect(window.contains(saturday, calendar: weekdayCalendar) == false)
    }

    @Test("contains returns false during lunch")
    func containsFalseDuringLunch() {
        let window = WorkdayWindow(
            weekdays: Set([2, 3, 4, 5, 6]),
            dayRange: .init(start: .init(hour: 9, minute: 0), end: .init(hour: 17, minute: 0)),
            lunch: .init(start: .init(hour: 12, minute: 0), end: .init(hour: 13, minute: 0))
        )
        let noon = dateUTC(year: 2026, month: 5, day: 6, hour: 12)
        let twelvethirty = dateUTC(year: 2026, month: 5, day: 6, hour: 12, minute: 30)
        let onepm = dateUTC(year: 2026, month: 5, day: 6, hour: 13)  // end is exclusive — should pass
        #expect(window.contains(noon, calendar: weekdayCalendar) == false)
        #expect(window.contains(twelvethirty, calendar: weekdayCalendar) == false)
        #expect(window.contains(onepm, calendar: weekdayCalendar))
    }

    @Test("nextFireTime returns the next top-of-hour within workday")
    func nextFireTimeAdvancesToTopOfHour() {
        let window = WorkdayWindow(
            weekdays: Set([2, 3, 4, 5, 6]),
            dayRange: .init(start: .init(hour: 9, minute: 0), end: .init(hour: 17, minute: 0))
        )
        let now = dateUTC(year: 2026, month: 5, day: 6, hour: 14, minute: 23)
        let next = window.nextFireTime(after: now, cadence: .everyHour, calendar: weekdayCalendar)
        #expect(next == dateUTC(year: 2026, month: 5, day: 6, hour: 15))
    }

    @Test("nextFireTime skips lunch and lands on the next valid hour")
    func nextFireTimeSkipsLunch() {
        let window = WorkdayWindow(
            weekdays: Set([2, 3, 4, 5, 6]),
            dayRange: .init(start: .init(hour: 9, minute: 0), end: .init(hour: 17, minute: 0)),
            lunch: .init(start: .init(hour: 12, minute: 0), end: .init(hour: 13, minute: 0))
        )
        let now = dateUTC(year: 2026, month: 5, day: 6, hour: 11, minute: 30)
        let next = window.nextFireTime(after: now, cadence: .everyHour, calendar: weekdayCalendar)
        // 12:00 is lunch, so the next fire is 13:00
        #expect(next == dateUTC(year: 2026, month: 5, day: 6, hour: 13))
    }

    @Test("nextFireTime jumps to next workday when end of day reached")
    func nextFireTimeJumpsToNextWorkday() {
        let window = WorkdayWindow(
            weekdays: Set([2, 3, 4, 5, 6]),
            dayRange: .init(start: .init(hour: 9, minute: 0), end: .init(hour: 17, minute: 0))
        )
        // 2026-05-08 is Friday at 16:30 → next fire is Monday 2026-05-11 at 9:00
        let fridayLate = dateUTC(year: 2026, month: 5, day: 8, hour: 16, minute: 30)
        let next = window.nextFireTime(after: fridayLate, cadence: .everyHour, calendar: weekdayCalendar)
        #expect(next == dateUTC(year: 2026, month: 5, day: 11, hour: 9))
    }

    @Test("CheckInCadence.everyHour has 3600s interval")
    func cadenceIntervals() {
        #expect(CheckInCadence.everyHour.interval == 3600)
        #expect(CheckInCadence.everyHalfHour.interval == 1800)
        #expect(CheckInCadence.custom(900).interval == 900)
        #expect(CheckInCadence.custom(10).interval == 60)  // clamped to 60s min
    }
}
