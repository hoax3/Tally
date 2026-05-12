import Foundation
import GRDB

public enum Migrations {
    public static func migrate(_ db: Database) async throws {
        var migrator = DatabaseMigrator()

        migrator.registerMigration("v1_time_entries") { db in
            try db.create(table: "time_entries") { t in
                t.column("id", .text).primaryKey().notNull()
                t.column("hour_start", .datetime).notNull()
                t.column("hour_end", .datetime).notNull()
                t.column("description", .text).notNull().defaults(to: "")
                t.column("status", .text).notNull()
                t.column("source_kind", .text).notNull()
                t.column("source_provider_id", .text)
                t.column("source_model_id", .text)
                t.column("billable", .boolean).notNull().defaults(to: true)
                t.column("project_sink_id", .text)
                t.column("project_external_id", .text)
                t.column("project_display_name", .text)
                t.column("created_at", .datetime).notNull()
                t.column("updated_at", .datetime).notNull()
            }
            try db.create(index: "idx_time_entries_hour_start", on: "time_entries", columns: ["hour_start"])
        }

        try migrator.migrate(db.writer)
    }
}
