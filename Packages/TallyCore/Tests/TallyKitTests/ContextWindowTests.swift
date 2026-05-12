import Testing
import Foundation
@testable import TallyKit

@Suite("ContextWindow")
struct ContextWindowTests {
    @Test("dominantFrontApp returns the most-frequent app across snapshots")
    func dominantFrontAppReturnsMostFrequent() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let snapshots = [
            ContextSnapshot(capturedAt: start, frontApp: "Xcode", windowTitle: nil, calendarEventID: nil),
            ContextSnapshot(capturedAt: start.addingTimeInterval(60), frontApp: "Xcode", windowTitle: nil, calendarEventID: nil),
            ContextSnapshot(capturedAt: start.addingTimeInterval(120), frontApp: "Slack", windowTitle: nil, calendarEventID: nil),
        ]
        let window = ContextWindow(hourStart: start, snapshots: snapshots, calendarEvents: [])
        #expect(window.dominantFrontApp == "Xcode")
    }

    @Test("dominantFrontApp returns nil for empty snapshots")
    func dominantFrontAppNilWhenEmpty() {
        let window = ContextWindow(
            hourStart: Date(),
            snapshots: [],
            calendarEvents: []
        )
        #expect(window.dominantFrontApp == nil)
    }

    @Test("appBreakdown produces sorted (app, count) pairs")
    func appBreakdownSortedByCount() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let snapshots = [
            ContextSnapshot(capturedAt: start, frontApp: "Slack", windowTitle: nil, calendarEventID: nil),
            ContextSnapshot(capturedAt: start, frontApp: "Xcode", windowTitle: nil, calendarEventID: nil),
            ContextSnapshot(capturedAt: start, frontApp: "Xcode", windowTitle: nil, calendarEventID: nil),
            ContextSnapshot(capturedAt: start, frontApp: "Xcode", windowTitle: nil, calendarEventID: nil),
            ContextSnapshot(capturedAt: start, frontApp: "Slack", windowTitle: nil, calendarEventID: nil),
        ]
        let window = ContextWindow(hourStart: start, snapshots: snapshots, calendarEvents: [])
        let breakdown = window.appBreakdown
        #expect(breakdown.count == 2)
        #expect(breakdown[0].app == "Xcode" && breakdown[0].count == 3)
        #expect(breakdown[1].app == "Slack" && breakdown[1].count == 2)
    }
}
