import Testing
import Foundation
import TallyKit
import TallyTesting
@testable import ContextObservers

@Suite("ActiveAppObserver")
struct ActiveAppObserverTests {
    @Test("makeSnapshot uses provided front app, window title, calendar id, and clock")
    func makeSnapshotUsesArgs() {
        let clock = FixedClock(now: Fixtures.referenceInstant)
        let snap = ActiveAppObserver.makeSnapshot(
            frontApp: "Slack",
            windowTitle: "#general",
            calendarEventID: "evt-1",
            clock: clock
        )
        #expect(snap.capturedAt == Fixtures.referenceInstant)
        #expect(snap.frontApp == "Slack")
        #expect(snap.windowTitle == "#general")
        #expect(snap.calendarEventID == "evt-1")
    }

    @Test("makeSnapshot omits window title when nil")
    func makeSnapshotOmitsNilTitle() {
        let snap = ActiveAppObserver.makeSnapshot(
            frontApp: "Finder",
            windowTitle: nil,
            calendarEventID: nil,
            clock: SystemClock()
        )
        #expect(snap.windowTitle == nil)
        #expect(snap.calendarEventID == nil)
    }
}
