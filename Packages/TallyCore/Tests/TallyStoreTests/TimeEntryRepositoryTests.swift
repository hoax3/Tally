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
}
