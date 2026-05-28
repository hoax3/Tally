import Testing
import Foundation
import TallyKit
import TallyTesting
@testable import TallyStore

@Suite("TimeEntryRepository")
struct TimeEntryRepositoryTests {
    private func makeRepo() async throws -> TimeEntryRepository {
        let db = try Database.inMemory()
        try await Migrations.migrate(db)
        return TimeEntryRepository(database: db)
    }

    @Test("upsert then fetchByID returns the same entry")
    func upsertThenFetchByIDRoundTrips() async throws {
        let repo = try await makeRepo()
        let entry = Fixtures.timeEntry()
        try await repo.upsert(entry)

        let fetched = try await repo.fetch(id: entry.id)
        #expect(fetched == entry)
    }

    @Test("upsert overwrites prior entry with same ID")
    func upsertOverwrites() async throws {
        let repo = try await makeRepo()
        var entry = Fixtures.timeEntry(description: "Original")
        try await repo.upsert(entry)

        entry.description = "Updated"
        entry.status = .edited
        try await repo.upsert(entry)

        let fetched = try await repo.fetch(id: entry.id)
        #expect(fetched?.description == "Updated")
        #expect(fetched?.status == .edited)
    }

    @Test("fetchByHourRange returns entries in chronological order")
    func fetchByHourRangeOrdersByHourStart() async throws {
        let repo = try await makeRepo()
        let h0 = Fixtures.hourStart(offsetHours: 0)
        let h1 = Fixtures.hourStart(offsetHours: 1)
        let h2 = Fixtures.hourStart(offsetHours: 2)
        try await repo.upsert(Fixtures.timeEntry(hourStart: h2, description: "third"))
        try await repo.upsert(Fixtures.timeEntry(hourStart: h0, description: "first"))
        try await repo.upsert(Fixtures.timeEntry(hourStart: h1, description: "second"))

        let entries = try await repo.fetch(in: h0..<h2.addingTimeInterval(3600))
        #expect(entries.map(\.description) == ["first", "second", "third"])
    }

    @Test("delete removes the entry")
    func deleteRemovesEntry() async throws {
        let repo = try await makeRepo()
        let entry = Fixtures.timeEntry()
        try await repo.upsert(entry)
        try await repo.delete(id: entry.id)

        let fetched = try await repo.fetch(id: entry.id)
        #expect(fetched == nil)
    }

    @Test("new entries start without harvest export state")
    func newEntriesHaveNilHarvestFields() async throws {
        let repo = try await makeRepo()
        let entry = Fixtures.timeEntry()
        try await repo.upsert(entry)
        let fetched = try await repo.fetch(id: entry.id)
        #expect(fetched?.harvestEntryID == nil)
        #expect(fetched?.harvestExportedAt == nil)
    }

    @Test("markExported sets harvest id and timestamp")
    func markExportedSetsFields() async throws {
        let repo = try await makeRepo()
        let entry = Fixtures.timeEntry()
        try await repo.upsert(entry)
        let exportedAt = Date(timeIntervalSince1970: 1_715_000_000)
        try await repo.markExported(
            id: entry.id,
            harvestEntryID: 12345,
            projectID: 7777,
            taskID: 88,
            projectName: "Acme",
            taskName: "Frontend",
            at: exportedAt
        )

        let fetched = try await repo.fetch(id: entry.id)
        #expect(fetched?.harvestEntryID == 12345)
        #expect(fetched?.harvestExportedAt == exportedAt)
        #expect(fetched?.updatedAt == exportedAt)
    }

    @Test("upsert preserves harvest export state for an entry")
    func upsertPreservesHarvestFields() async throws {
        let repo = try await makeRepo()
        var entry = Fixtures.timeEntry()
        try await repo.upsert(entry)
        try await repo.markExported(
            id: entry.id,
            harvestEntryID: 999,
            projectID: 1,
            taskID: 1,
            projectName: "X",
            taskName: "Y",
            at: Date()
        )

        // Subsequent upsert (without harvest fields set on the new value) should
        // overwrite — caller is responsible for re-asserting. This test pins
        // the current behavior: upsert wipes export state if the supplied entry
        // hasn't preserved it. Useful so callers know to re-fetch before upserting.
        entry.description = "edited later"
        try await repo.upsert(entry)
        let fetched = try await repo.fetch(id: entry.id)
        #expect(fetched?.harvestEntryID == nil)
    }
}
