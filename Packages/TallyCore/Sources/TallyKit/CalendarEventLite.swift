import Foundation

public struct CalendarEventLite: Equatable, Hashable, Codable, Sendable {
    public let id: String
    public let title: String
    public let attendees: [String]
    public let notes: String?
    public let start: Date
    public let end: Date

    public init(
        id: String,
        title: String,
        attendees: [String],
        notes: String?,
        start: Date,
        end: Date
    ) {
        self.id = id
        self.title = title
        self.attendees = attendees
        self.notes = notes
        self.start = start
        self.end = end
    }

    public func overlaps(_ range: Range<Date>) -> Bool {
        start < range.upperBound && end > range.lowerBound
    }
}
