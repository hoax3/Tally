import Testing
import Foundation
import TallyKit

@Suite("IdleHourDetector")
struct IdleHourDetectorTests {
    @Test("idle when no events and single app")
    func singleAppNoEvents() {
        let hour = Date(timeIntervalSince1970: 1_700_000_000)
        let window = ContextWindow(
            hourStart: hour,
            snapshots: [
                ContextSnapshot(capturedAt: hour, frontApp: "Finder", windowTitle: nil, calendarEventID: nil),
                ContextSnapshot(capturedAt: hour.addingTimeInterval(60), frontApp: "Finder", windowTitle: nil, calendarEventID: nil),
            ],
            calendarEvents: []
        )
        #expect(IdleHourDetector.isIdle(window: window))
    }

    @Test("not idle when calendar event overlaps")
    func calendarEventBlocksIdle() {
        let hour = Date(timeIntervalSince1970: 1_700_000_000)
        let window = ContextWindow(
            hourStart: hour,
            snapshots: [],
            calendarEvents: [
                CalendarEventLite(
                    id: "1",
                    title: "Standup",
                    attendees: [],
                    notes: nil,
                    start: hour,
                    end: hour.addingTimeInterval(1800)
                ),
            ]
        )
        #expect(!IdleHourDetector.isIdle(window: window))
    }

    @Test("not idle when multiple distinct apps")
    func multipleApps() {
        let hour = Date(timeIntervalSince1970: 1_700_000_000)
        let window = ContextWindow(
            hourStart: hour,
            snapshots: [
                ContextSnapshot(capturedAt: hour, frontApp: "Xcode", windowTitle: "a.swift", calendarEventID: nil),
                ContextSnapshot(capturedAt: hour.addingTimeInterval(120), frontApp: "Slack", windowTitle: "general", calendarEventID: nil),
            ],
            calendarEvents: []
        )
        #expect(!IdleHourDetector.isIdle(window: window))
    }
}
