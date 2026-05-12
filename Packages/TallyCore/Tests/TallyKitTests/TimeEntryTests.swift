import Testing
import Foundation
@testable import TallyKit

@Suite("TimeEntry")
struct TimeEntryTests {
    @Test("hourEnd equals hourStart plus 3600 seconds")
    func hourEndIsHourStartPlusOneHour() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let entry = TimeEntry.draft(hourStart: start, description: "")
        #expect(entry.hourEnd.timeIntervalSince(entry.hourStart) == 3600)
    }

    @Test("draft factory produces .draft status and .userTyped(empty) source")
    func draftFactoryDefaults() {
        let entry = TimeEntry.draft(hourStart: .now, description: "x")
        #expect(entry.status == .draft)
        #expect(entry.description == "x")
        #expect(entry.billable == true)
        #expect(entry.projectRef == nil)
        #expect(entry.source == .userTyped)
    }

    @Test("draft uses injected clock for createdAt and updatedAt")
    func draftUsesInjectedClock() {
        let fixed = Date(timeIntervalSince1970: 1_700_000_000)
        let entry = TimeEntry.draft(
            hourStart: .now,
            description: "",
            clock: FixedClock(now: fixed)
        )
        #expect(entry.createdAt == fixed)
        #expect(entry.updatedAt == fixed)
    }

    @Test("Status and Source are Codable round-trip safe")
    func statusAndSourceCodableRoundTrip() throws {
        let original = TimeEntry(
            id: UUID(),
            hourStart: Date(timeIntervalSince1970: 1_700_000_000),
            hourEnd: Date(timeIntervalSince1970: 1_700_003_600),
            description: "Work",
            status: .confirmed,
            source: .ai(providerID: "claude", modelID: "claude-opus-4-7"),
            billable: true,
            projectRef: nil,
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            updatedAt: Date(timeIntervalSince1970: 1_700_000_005)
        )
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(TimeEntry.self, from: data)
        #expect(decoded == original)
    }
}
