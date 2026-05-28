import Foundation
import TallyKit

/// Pure formatter: turns a list of TimeEntry records into a CSV string with
/// a fixed header. No I/O — the caller writes the result to disk. Kept
/// dependency-free so it can be unit-tested in isolation.
enum CSVExporter {
    static let header: [String] = [
        "date", "start", "end", "hours",
        "description", "status", "billable",
        "harvest_project", "harvest_task",
        "harvest_exported_at", "harvest_entry_id",
    ]

    static func format(_ entries: [TimeEntry]) -> String {
        var lines: [String] = []
        lines.append(header.joined(separator: ","))
        for entry in entries.sorted(by: { $0.hourStart < $1.hourStart }) {
            lines.append(row(for: entry))
        }
        // Trailing newline matches the convention most spreadsheets expect.
        return lines.joined(separator: "\n") + "\n"
    }

    private static func row(for entry: TimeEntry) -> String {
        let date = dateFormatter.string(from: entry.hourStart)
        let start = timeFormatter.string(from: entry.hourStart)
        let end = timeFormatter.string(from: entry.hourEnd)
        let hours = String(format: "%.2f", entry.hourEnd.timeIntervalSince(entry.hourStart) / 3600.0)
        let cells: [String] = [
            date,
            start,
            end,
            hours,
            entry.description,
            entry.status.rawValue,
            entry.billable ? "true" : "false",
            entry.harvestProjectName ?? "",
            entry.harvestTaskName ?? "",
            entry.harvestExportedAt.map { isoFormatter.string(from: $0) } ?? "",
            entry.harvestEntryID.map(String.init) ?? "",
        ]
        return cells.map(escape).joined(separator: ",")
    }

    /// CSV-escape: wrap in double quotes if the cell contains a comma,
    /// double-quote, or newline; double-up any embedded quotes.
    private static func escape(_ cell: String) -> String {
        let needsQuoting = cell.contains(",") || cell.contains("\"") || cell.contains("\n") || cell.contains("\r")
        if !needsQuoting { return cell }
        let escaped = cell.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(escaped)\""
    }

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone.current
        return f
    }()

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone.current
        return f
    }()

    nonisolated(unsafe) private static let isoFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()
}
