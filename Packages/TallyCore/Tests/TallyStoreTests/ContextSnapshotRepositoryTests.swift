import Testing
import Foundation
import TallyKit
import TallyTesting
@testable import TallyStore

@Suite("ContextSnapshotRepository")
struct ContextSnapshotRepositoryTests {
    private func makeRepo() async throws -> ContextSnapshotRepository {
        let db = try Database.inMemory()
        try await Migrations.migrate(db)
        return ContextSnapshotRepository(database: db)
    }

    @Test("insert + fetchByRange returns chronological")
    func insertAndFetchByRange() async throws {
        let repo = try await makeRepo()
        let h0 = Fixtures.hourStart()
        try await repo.insert(Fixtures.snapshot(at: h0.addingTimeInterval(120), frontApp: "B"))
        try await repo.insert(Fixtures.snapshot(at: h0.addingTimeInterval(60), frontApp: "A"))

        let snapshots = try await repo.fetch(in: h0..<h0.addingTimeInterval(3600))
        #expect(snapshots.map(\.frontApp) == ["A", "B"])
    }

    @Test("pruneOlderThan deletes snapshots before the cutoff")
    func pruneOlderThanDeletes() async throws {
        let repo = try await makeRepo()
        let h0 = Fixtures.hourStart()
        let old = h0.addingTimeInterval(-86_400 * 8)
        let recent = h0.addingTimeInterval(-86_400)

        try await repo.insert(Fixtures.snapshot(at: old, frontApp: "Old"))
        try await repo.insert(Fixtures.snapshot(at: recent, frontApp: "Recent"))

        let cutoff = h0.addingTimeInterval(-86_400 * 7)
        try await repo.pruneOlderThan(cutoff)

        let all = try await repo.fetch(in: old.addingTimeInterval(-1)..<h0.addingTimeInterval(1))
        #expect(all.map(\.frontApp) == ["Recent"])
    }
}
