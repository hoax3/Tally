import Testing
import Foundation
@testable import TallyKit

@Suite("ContextSnapshot")
struct ContextSnapshotTests {
    @Test("ContextSnapshot stores all fields")
    func contextSnapshotStoresFields() {
        let snap = ContextSnapshot(
            capturedAt: Date(timeIntervalSince1970: 1_700_000_000),
            frontApp: "Xcode",
            windowTitle: "TimeEntry.swift — billy-ng",
            calendarEventID: "evt-42"
        )
        #expect(snap.frontApp == "Xcode")
        #expect(snap.windowTitle == "TimeEntry.swift — billy-ng")
        #expect(snap.calendarEventID == "evt-42")
    }

    @Test("ContextSnapshot allows nil window title and event")
    func contextSnapshotAllowsNilOptionals() {
        let snap = ContextSnapshot(
            capturedAt: Date(),
            frontApp: "Slack",
            windowTitle: nil,
            calendarEventID: nil
        )
        #expect(snap.windowTitle == nil)
        #expect(snap.calendarEventID == nil)
    }
}
