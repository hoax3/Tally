import Foundation
import TallyKit

public enum Fixtures {
    public static let referenceInstant = Date(timeIntervalSince1970: 1_700_000_000)

    public static func hourStart(offsetHours: Int = 0) -> Date {
        referenceInstant.addingTimeInterval(TimeInterval(offsetHours) * 3600)
    }

    public static func snapshot(
        at instant: Date = Fixtures.referenceInstant,
        frontApp: String = "Xcode",
        windowTitle: String? = "Editor.swift",
        calendarEventID: String? = nil
    ) -> ContextSnapshot {
        ContextSnapshot(
            capturedAt: instant,
            frontApp: frontApp,
            windowTitle: windowTitle,
            calendarEventID: calendarEventID
        )
    }

    public static func calendarEvent(
        id: String = "evt-1",
        title: String = "Design sync",
        attendees: [String] = ["alice@example.com"],
        start: Date = Fixtures.referenceInstant,
        durationMinutes: Int = 30
    ) -> CalendarEventLite {
        CalendarEventLite(
            id: id,
            title: title,
            attendees: attendees,
            notes: nil,
            start: start,
            end: start.addingTimeInterval(TimeInterval(durationMinutes) * 60)
        )
    }

    public static func contextWindow(
        hourStart: Date = Fixtures.referenceInstant,
        appUsage: [String: Int] = ["Xcode": 40, "Slack": 20],
        events: [CalendarEventLite] = []
    ) -> ContextWindow {
        var snapshots: [ContextSnapshot] = []
        var minute = 0
        for (app, count) in appUsage {
            for _ in 0..<count {
                snapshots.append(
                    snapshot(
                        at: hourStart.addingTimeInterval(TimeInterval(minute) * 60),
                        frontApp: app
                    )
                )
                minute += 1
            }
        }
        return ContextWindow(hourStart: hourStart, snapshots: snapshots, calendarEvents: events)
    }

    public static func timeEntry(
        hourStart: Date = Fixtures.referenceInstant,
        description: String = "Review PR",
        status: TimeEntry.Status = .confirmed,
        source: TimeEntry.Source = .userTyped,
        id: UUID = UUID(),
        createdAt: Date = Fixtures.referenceInstant
    ) -> TimeEntry {
        TimeEntry(
            id: id,
            hourStart: hourStart,
            hourEnd: hourStart.addingTimeInterval(3600),
            description: description,
            status: status,
            source: source,
            billable: true,
            projectRef: nil,
            createdAt: createdAt,
            updatedAt: createdAt
        )
    }
}
