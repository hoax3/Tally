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

        migrator.registerMigration("v2_context_snapshots") { db in
            try db.create(table: "context_snapshots") { t in
                t.autoIncrementedPrimaryKey("rowid")
                t.column("captured_at", .datetime).notNull()
                t.column("front_app", .text).notNull()
                t.column("window_title", .text)
                t.column("calendar_event_id", .text)
            }
            try db.create(index: "idx_context_snapshots_captured_at", on: "context_snapshots", columns: ["captured_at"])
        }

        migrator.registerMigration("v3_harvest_export_state") { db in
            // Track which time_entries have been pushed to Harvest so the
            // "Export Today" action can skip duplicates on repeat presses.
            try db.alter(table: "time_entries") { t in
                t.add(column: "harvest_entry_id", .integer)
                t.add(column: "harvest_exported_at", .datetime)
            }
        }

        migrator.registerMigration("v4_harvest_project_task") { db in
            // Persist the Harvest project + task an entry was exported under,
            // along with their display names captured at export time. Lets the
            // History view show what the entry was billed against without
            // re-fetching from Harvest.
            try db.alter(table: "time_entries") { t in
                t.add(column: "harvest_project_id", .integer)
                t.add(column: "harvest_task_id", .integer)
                t.add(column: "harvest_project_name", .text)
                t.add(column: "harvest_task_name", .text)
            }
        }

        try migrator.migrate(db.writer)
    }
}
