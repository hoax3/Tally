import Testing
import Foundation
import TallyKit
@testable import Tally

@Suite("CSVExporter")
struct CSVExporterTests {
    private func entry(
        hourStart: Date,
        description: String,
        status: TimeEntry.Status = .confirmed,
        billable: Bool = true,
        harvestProjectName: String? = nil,
        harvestTaskName: String? = nil,
        harvestEntryID: Int64? = nil
    ) -> TimeEntry {
        TimeEntry(
            id: UUID(),
            hourStart: hourStart,
            hourEnd: hourStart.addingTimeInterval(3600),
            description: description,
            status: status,
            source: .userTyped,
            billable: billable,
            projectRef: nil,
            createdAt: hourStart,
            updatedAt: hourStart,
            harvestEntryID: harvestEntryID,
            harvestExportedAt: nil,
            harvestProjectID: nil,
            harvestTaskID: nil,
            harvestProjectName: harvestProjectName,
            harvestTaskName: harvestTaskName
        )
    }

    private func dateUTC(_ year: Int, _ month: Int, _ day: Int, _ hour: Int) -> Date {
        var c = DateComponents()
        c.year = year; c.month = month; c.day = day; c.hour = hour
        c.timeZone = .current
        return Calendar.current.date(from: c)!
    }

    @Test("emits header + correct row count")
    func headerAndRowCount() {
        let csv = CSVExporter.format([
            entry(hourStart: dateUTC(2026, 5, 19, 9), description: "A"),
            entry(hourStart: dateUTC(2026, 5, 19, 10), description: "B"),
        ])
        let lines = csv.split(separator: "\n", omittingEmptySubsequences: true)
        #expect(lines.count == 3) // header + 2 data rows
        #expect(lines[0].contains("date,start,end,hours,description"))
    }

    @Test("escapes commas, quotes, and newlines in description")
    func escapesSpecialChars() {
        let e = entry(hourStart: dateUTC(2026, 5, 19, 9), description: #"PR review, "Acme" project"#)
        let csv = CSVExporter.format([e])
        // The cell should be wrapped in quotes with embedded quotes doubled.
        #expect(csv.contains(#""PR review, ""Acme"" project""#))
    }

    @Test("includes harvest project and task when set")
    func harvestFieldsAppearWhenExported() {
        let e = entry(
            hourStart: dateUTC(2026, 5, 19, 9),
            description: "X",
            harvestProjectName: "Acme",
            harvestTaskName: "Frontend",
            harvestEntryID: 12345
        )
        let csv = CSVExporter.format([e])
        #expect(csv.contains("Acme"))
        #expect(csv.contains("Frontend"))
        #expect(csv.contains("12345"))
    }

    @Test("sorts entries chronologically regardless of input order")
    func sortsByHourStart() {
        let later = entry(hourStart: dateUTC(2026, 5, 19, 14), description: "later")
        let earlier = entry(hourStart: dateUTC(2026, 5, 19, 9), description: "earlier")
        let csv = CSVExporter.format([later, earlier])
        let earlierIdx = csv.range(of: "earlier")!.lowerBound
        let laterIdx = csv.range(of: "later")!.lowerBound
        #expect(earlierIdx < laterIdx)
    }

    @Test("hours column shows 1.00 for one-hour entries")
    func hoursFormatted() {
        let e = entry(hourStart: dateUTC(2026, 5, 19, 9), description: "X")
        let csv = CSVExporter.format([e])
        #expect(csv.contains(",1.00,"))
    }

    @Test("empty input yields header-only output")
    func emptyInput() {
        let csv = CSVExporter.format([])
        let lines = csv.split(separator: "\n", omittingEmptySubsequences: true)
        #expect(lines.count == 1)
        #expect(lines[0].contains("date,start,end"))
    }
}
