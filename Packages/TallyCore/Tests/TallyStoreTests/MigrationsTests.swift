import Testing
import Foundation
import GRDB
@testable import TallyStore

@Suite("Migrations")
struct MigrationsTests {
    @Test("migrate creates time_entries table")
    func migrateCreatesTimeEntriesTable() async throws {
        let db = try Database.inMemory()
        try await Migrations.migrate(db)

        let exists = try await db.read { db in
            try Bool.fetchOne(
                db,
                sql: "SELECT 1 FROM sqlite_master WHERE type='table' AND name='time_entries'"
            ) ?? false
        }
        #expect(exists)
    }

    @Test("migrate is idempotent")
    func migrateIsIdempotent() async throws {
        let db = try Database.inMemory()
        try await Migrations.migrate(db)
        try await Migrations.migrate(db)

        let exists = try await db.read { db in
            try Bool.fetchOne(
                db,
                sql: "SELECT 1 FROM sqlite_master WHERE type='table' AND name='time_entries'"
            ) ?? false
        }
        #expect(exists)
    }
}
