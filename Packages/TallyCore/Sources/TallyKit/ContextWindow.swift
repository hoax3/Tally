import Foundation

public struct ContextWindow: Equatable, Sendable {
    public let hourStart: Date
    public let snapshots: [ContextSnapshot]
    public let calendarEvents: [CalendarEventLite]

    public init(
        hourStart: Date,
        snapshots: [ContextSnapshot],
        calendarEvents: [CalendarEventLite]
    ) {
        self.hourStart = hourStart
        self.snapshots = snapshots
        self.calendarEvents = calendarEvents
    }

    public var hourEnd: Date {
        hourStart.addingTimeInterval(3600)
    }

    public struct AppCount: Equatable, Sendable {
        public let app: String
        public let count: Int
    }

    public var appBreakdown: [AppCount] {
        let grouped = Dictionary(grouping: snapshots, by: { $0.frontApp })
        return grouped
            .map { AppCount(app: $0.key, count: $0.value.count) }
            .sorted { lhs, rhs in
                if lhs.count != rhs.count { return lhs.count > rhs.count }
                return lhs.app < rhs.app
            }
    }

    public var dominantFrontApp: String? {
        appBreakdown.first?.app
    }
}
