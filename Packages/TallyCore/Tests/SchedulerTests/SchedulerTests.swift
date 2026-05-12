import Testing
import Foundation
import TallyKit
@testable import Scheduler

@Suite("Scheduler")
struct SchedulerTests {
    private var utcCalendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }

    private func dateUTC(year: Int, month: Int, day: Int, hour: Int, minute: Int = 0) -> Date {
        var comps = DateComponents()
        comps.year = year; comps.month = month; comps.day = day
        comps.hour = hour; comps.minute = minute
        comps.timeZone = TimeZone(identifier: "UTC")
        return utcCalendar.date(from: comps)!
    }

    @Test("nextFireTime delegates to WorkdayWindow with the configured cadence")
    func nextFireTimeMatchesWindow() {
        let window = WorkdayWindow(
            weekdays: Set([2, 3, 4, 5, 6]),
            dayRange: .init(start: .init(hour: 9, minute: 0), end: .init(hour: 17, minute: 0))
        )
        let scheduler = Scheduler(
            window: window,
            cadence: .everyHour,
            clock: SystemClock(),
            calendar: utcCalendar,
            onFire: { _ in }
        )
        let now = dateUTC(year: 2026, month: 5, day: 6, hour: 14, minute: 23)
        #expect(scheduler.nextFireTime(after: now) == dateUTC(year: 2026, month: 5, day: 6, hour: 15))
    }

    @Test("fire(at:) invokes the onFire handler with the provided instant")
    func fireInvokesHandler() async {
        let captured = FireCapture()
        let scheduler = Scheduler(
            window: WorkdayWindow(
                weekdays: Set([1, 2, 3, 4, 5, 6, 7]),
                dayRange: .init(start: .init(hour: 0, minute: 0), end: .init(hour: 23, minute: 59))
            ),
            cadence: .everyHour,
            onFire: { date in await captured.record(date) }
        )
        let instant = dateUTC(year: 2026, month: 5, day: 6, hour: 15)
        await scheduler.fire(at: instant)
        let recorded = await captured.recorded
        #expect(recorded == [instant])
    }

    @Test("start then stop cancels the loop without firing")
    func startStopDoesNotFireImmediately() async {
        let captured = FireCapture()
        let scheduler = Scheduler(
            window: WorkdayWindow(
                weekdays: Set([2, 3, 4, 5, 6]),
                dayRange: .init(start: .init(hour: 9, minute: 0), end: .init(hour: 17, minute: 0))
            ),
            cadence: .everyHour,
            onFire: { date in await captured.record(date) }
        )
        scheduler.start()
        // Give the loop a moment to schedule, then immediately stop.
        try? await Task.sleep(for: .milliseconds(50))
        scheduler.stop()
        // Wait briefly to confirm nothing fires after stop.
        try? await Task.sleep(for: .milliseconds(100))
        let recorded = await captured.recorded
        #expect(recorded.isEmpty)
    }
}

actor FireCapture {
    private(set) var recorded: [Date] = []
    func record(_ date: Date) { recorded.append(date) }
}
