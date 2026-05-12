import Testing
import Foundation
import GRDB
@testable import TallyStore

@Suite("Database")
struct DatabaseTests {
    @Test("inMemory() opens a database that allows simple reads")
    func inMemoryAllowsReads() async throws {
        let db = try Database.inMemory()
        let result = try await db.read { db in
            try Int.fetchOne(db, sql: "SELECT 1")
        }
        #expect(result == 1)
    }

    @Test("path() opens a database at the given URL and persists data")
    func filePathPersistsAcrossOpens() async throws {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("tally-test-\(UUID().uuidString).sqlite")
        defer { try? FileManager.default.removeItem(at: tmp) }

        let db1 = try Database.at(url: tmp)
        try await db1.write { db in
            try db.execute(sql: "CREATE TABLE foo (x INTEGER)")
            try db.execute(sql: "INSERT INTO foo VALUES (42)")
        }

        let db2 = try Database.at(url: tmp)
        let value = try await db2.read { db in
            try Int.fetchOne(db, sql: "SELECT x FROM foo")
        }
        #expect(value == 42)
    }
}
