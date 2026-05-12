import Testing
import Foundation
@testable import TallyKit

@Suite("CalendarEventLite")
struct CalendarEventLiteTests {
    @Test("overlap detects events that intersect a range")
    func overlapDetectsIntersectingEvents() {
        let event = CalendarEventLite(
            id: "evt-1",
            title: "Standup",
            attendees: ["alice@example.com"],
            notes: nil,
            start: Date(timeIntervalSince1970: 1_700_000_000),
            end: Date(timeIntervalSince1970: 1_700_001_800)
        )
        let hourStart = Date(timeIntervalSince1970: 1_700_000_000)
        let hourEnd = Date(timeIntervalSince1970: 1_700_003_600)
        #expect(event.overlaps(hourStart..<hourEnd))
    }

    @Test("overlap returns false for non-intersecting ranges")
    func overlapReturnsFalseForNonIntersecting() {
        let event = CalendarEventLite(
            id: "evt-1",
            title: "Standup",
            attendees: [],
            notes: nil,
            start: Date(timeIntervalSince1970: 1_700_010_000),
            end: Date(timeIntervalSince1970: 1_700_011_800)
        )
        let hourStart = Date(timeIntervalSince1970: 1_700_000_000)
        let hourEnd = Date(timeIntervalSince1970: 1_700_003_600)
        #expect(event.overlaps(hourStart..<hourEnd) == false)
    }
}
