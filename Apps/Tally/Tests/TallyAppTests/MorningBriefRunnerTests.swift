import Testing
import Foundation
@testable import Tally

@Suite("MorningBriefRunner.nextFireTime")
struct MorningBriefRunnerTests {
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

    private func enabledSettings() -> AppSettings {
        var s = AppSettings()
        s.morningBriefEnabled = true
        s.morningBriefAt = .init(hour: 8, minute: 50)
        s.workdayWeekdays = Set([2, 3, 4, 5, 6])  // Mon-Fri
        return s
    }

    @Test("returns nil when brief is disabled")
    func disabledYieldsNil() {
        var s = enabledSettings()
        s.morningBriefEnabled = false
        let now = dateUTC(year: 2026, month: 5, day: 6, hour: 7)
        #expect(MorningBriefRunner.nextFireTime(after: now, settings: s, lastFired: nil, calendar: utc) == nil)
    }

    @Test("returns today's brief moment when before brief on a workday")
    func returnsTodaysBriefWhenEarly() {
        let s = enabledSettings()
        // 2026-05-06 is Wednesday (workday). 7am is before 8:50.
        let now = dateUTC(year: 2026, month: 5, day: 6, hour: 7)
        let expected = dateUTC(year: 2026, month: 5, day: 6, hour: 8, minute: 50)
        #expect(MorningBriefRunner.nextFireTime(after: now, settings: s, lastFired: nil, calendar: utc) == expected)
    }

    @Test("past-due brief defers to next workday, never surprise-fires today")
    func pastDueWaitsForTomorrow() {
        let s = enabledSettings()
        // Wednesday 2pm — today's 8:50 brief is past-due and not yet fired.
        let now = dateUTC(year: 2026, month: 5, day: 6, hour: 14)
        let expected = dateUTC(year: 2026, month: 5, day: 7, hour: 8, minute: 50)
        #expect(MorningBriefRunner.nextFireTime(after: now, settings: s, lastFired: nil, calendar: utc) == expected)
    }

    @Test("skips to next workday if already fired today")
    func skipsToNextDayWhenAlreadyFired() {
        let s = enabledSettings()
        // 2026-05-06 is Wednesday. Fired at 9am today.
        let lastFired = dateUTC(year: 2026, month: 5, day: 6, hour: 9)
        let now = dateUTC(year: 2026, month: 5, day: 6, hour: 14)
        let expected = dateUTC(year: 2026, month: 5, day: 7, hour: 8, minute: 50)  // Thu 8:50
        #expect(MorningBriefRunner.nextFireTime(after: now, settings: s, lastFired: lastFired, calendar: utc) == expected)
    }

    @Test("skips weekend days to land on Monday")
    func jumpsWeekendsToMonday() {
        let s = enabledSettings()
        // 2026-05-08 = Friday. Already fired today. Next brief should be Mon May 11.
        let lastFired = dateUTC(year: 2026, month: 5, day: 8, hour: 9)
        let now = dateUTC(year: 2026, month: 5, day: 8, hour: 14)
        let expected = dateUTC(year: 2026, month: 5, day: 11, hour: 8, minute: 50)
        #expect(MorningBriefRunner.nextFireTime(after: now, settings: s, lastFired: lastFired, calendar: utc) == expected)
    }

    @Test("returns next workday when today is a weekend")
    func handlesWeekendNow() {
        let s = enabledSettings()
        // 2026-05-09 = Saturday.
        let now = dateUTC(year: 2026, month: 5, day: 9, hour: 8)
        let expected = dateUTC(year: 2026, month: 5, day: 11, hour: 8, minute: 50)  // Mon
        #expect(MorningBriefRunner.nextFireTime(after: now, settings: s, lastFired: nil, calendar: utc) == expected)
    }

    @Test("returns nil when no workdays are configured")
    func noWorkdaysYieldsNil() {
        var s = enabledSettings()
        s.workdayWeekdays = []
        let now = dateUTC(year: 2026, month: 5, day: 6, hour: 7)
        #expect(MorningBriefRunner.nextFireTime(after: now, settings: s, lastFired: nil, calendar: utc) == nil)
    }
}
