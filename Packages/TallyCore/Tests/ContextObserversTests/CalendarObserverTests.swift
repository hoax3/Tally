import Testing
import Foundation
import EventKit
import TallyKit
@testable import ContextObservers

@Suite("CalendarObserver")
struct CalendarObserverTests {
    @Test("mapEvents converts EKEvents to CalendarEventLite")
    func mapEventsConvertsAttributes() {
        let store = EKEventStore()
        let event = EKEvent(eventStore: store)
        event.title = "Standup"
        event.startDate = Date(timeIntervalSince1970: 1_700_000_000)
        event.endDate = Date(timeIntervalSince1970: 1_700_001_800)
        event.notes = "Sync up"

        let mapped = CalendarObserver.mapEvents([event])
        #expect(mapped.count == 1)
        #expect(mapped[0].title == "Standup")
        #expect(mapped[0].notes == "Sync up")
        #expect(mapped[0].start == event.startDate)
        #expect(mapped[0].end == event.endDate)
    }

    @Test("mapEvents skips events with empty title gracefully")
    func mapEventsHandlesEmptyTitle() {
        let store = EKEventStore()
        let event = EKEvent(eventStore: store)
        event.title = ""
        event.startDate = Date()
        event.endDate = Date().addingTimeInterval(60)
        let mapped = CalendarObserver.mapEvents([event])
        #expect(mapped.count == 1)
        #expect(mapped[0].title == "")
    }
}
