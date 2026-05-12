import Foundation
import GRDB
import TallyKit

public struct TimeEntryRepository: Sendable {
    private let database: Database

    public init(database: Database) {
        self.database = database
    }

    public func upsert(_ entry: TimeEntry) async throws {
        try await database.write { db in
            try db.execute(
                sql: """
                INSERT INTO time_entries
                    (id, hour_start, hour_end, description, status,
                     source_kind, source_provider_id, source_model_id,
                     billable, project_sink_id, project_external_id, project_display_name,
                     created_at, updated_at)
                VALUES
                    (:id, :hour_start, :hour_end, :description, :status,
                     :source_kind, :source_provider_id, :source_model_id,
                     :billable, :project_sink_id, :project_external_id, :project_display_name,
                     :created_at, :updated_at)
                ON CONFLICT(id) DO UPDATE SET
                    hour_start = excluded.hour_start,
                    hour_end = excluded.hour_end,
                    description = excluded.description,
                    status = excluded.status,
                    source_kind = excluded.source_kind,
                    source_provider_id = excluded.source_provider_id,
                    source_model_id = excluded.source_model_id,
                    billable = excluded.billable,
                    project_sink_id = excluded.project_sink_id,
                    project_external_id = excluded.project_external_id,
                    project_display_name = excluded.project_display_name,
                    updated_at = excluded.updated_at
                """,
                arguments: Self.arguments(for: entry)
            )
        }
    }

    public func fetch(id: UUID) async throws -> TimeEntry? {
        try await database.read { db in
            guard let row = try Row.fetchOne(
                db,
                sql: "SELECT * FROM time_entries WHERE id = ?",
                arguments: [id.uuidString]
            ) else { return nil }
            return Self.entry(from: row)
        }
    }

    public func fetch(in range: Range<Date>) async throws -> [TimeEntry] {
        try await database.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                SELECT * FROM time_entries
                WHERE hour_start >= ? AND hour_start < ?
                ORDER BY hour_start ASC
                """,
                arguments: [range.lowerBound, range.upperBound]
            )
            return rows.map(Self.entry(from:))
        }
    }

    public func delete(id: UUID) async throws {
        try await database.write { db in
            try db.execute(
                sql: "DELETE FROM time_entries WHERE id = ?",
                arguments: [id.uuidString]
            )
        }
    }

    private static func arguments(for entry: TimeEntry) -> StatementArguments {
        let kind: String
        let providerID: String?
        let modelID: String?
        switch entry.source {
        case .ai(let p, let m):
            kind = "ai"; providerID = p; modelID = m
        case .userTyped:
            kind = "userTyped"; providerID = nil; modelID = nil
        case .calendarImported:
            kind = "calendarImported"; providerID = nil; modelID = nil
        }

        return [
            "id": entry.id.uuidString,
            "hour_start": entry.hourStart,
            "hour_end": entry.hourEnd,
            "description": entry.description,
            "status": entry.status.rawValue,
            "source_kind": kind,
            "source_provider_id": providerID,
            "source_model_id": modelID,
            "billable": entry.billable,
            "project_sink_id": entry.projectRef?.sinkID,
            "project_external_id": entry.projectRef?.externalProjectID,
            "project_display_name": entry.projectRef?.displayName,
            "created_at": entry.createdAt,
            "updated_at": entry.updatedAt,
        ]
    }

    private static func entry(from row: Row) -> TimeEntry {
        let source: TimeEntry.Source
        switch row["source_kind"] as String {
        case "ai":
            source = .ai(
                providerID: row["source_provider_id"] ?? "",
                modelID: row["source_model_id"] ?? ""
            )
        case "calendarImported":
            source = .calendarImported
        default:
            source = .userTyped
        }

        let projectRef: ProjectRef?
        if
            let sinkID: String = row["project_sink_id"],
            let externalID: String = row["project_external_id"],
            let displayName: String = row["project_display_name"]
        {
            projectRef = ProjectRef(sinkID: sinkID, externalProjectID: externalID, displayName: displayName)
        } else {
            projectRef = nil
        }

        return TimeEntry(
            id: UUID(uuidString: row["id"]) ?? UUID(),
            hourStart: row["hour_start"],
            hourEnd: row["hour_end"],
            description: row["description"],
            status: TimeEntry.Status(rawValue: row["status"]) ?? .draft,
            source: source,
            billable: row["billable"],
            projectRef: projectRef,
            createdAt: row["created_at"],
            updatedAt: row["updated_at"]
        )
    }
}
