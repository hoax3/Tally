import Foundation
import GRDB
import TallyKit

public struct ContextSnapshotRepository: Sendable {
    private let database: Database

    public init(database: Database) {
        self.database = database
    }

    public func insert(_ snapshot: ContextSnapshot) async throws {
        try await database.write { db in
            try db.execute(
                sql: """
                INSERT INTO context_snapshots
                    (captured_at, front_app, window_title, calendar_event_id)
                VALUES (?, ?, ?, ?)
                """,
                arguments: [
                    snapshot.capturedAt,
                    snapshot.frontApp,
                    snapshot.windowTitle,
                    snapshot.calendarEventID,
                ]
            )
        }
    }

    public func fetch(in range: Range<Date>) async throws -> [ContextSnapshot] {
        try await database.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                SELECT * FROM context_snapshots
                WHERE captured_at >= ? AND captured_at < ?
                ORDER BY captured_at ASC
                """,
                arguments: [range.lowerBound, range.upperBound]
            )
            return rows.map { row in
                ContextSnapshot(
                    capturedAt: row["captured_at"],
                    frontApp: row["front_app"],
                    windowTitle: row["window_title"],
                    calendarEventID: row["calendar_event_id"]
                )
            }
        }
    }

    public func pruneOlderThan(_ cutoff: Date) async throws {
        try await database.write { db in
            try db.execute(
                sql: "DELETE FROM context_snapshots WHERE captured_at < ?",
                arguments: [cutoff]
            )
        }
    }
}
