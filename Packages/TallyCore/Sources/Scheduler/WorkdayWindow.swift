import Foundation

public struct WorkdayWindow: Equatable, Sendable {
    public struct TimeOfDay: Equatable, Codable, Sendable {
        public var hour: Int
        public var minute: Int
        public init(hour: Int, minute: Int) {
            self.hour = hour
            self.minute = minute
        }
        public var secondsFromMidnight: Int { hour * 3600 + minute * 60 }
    }

    public struct Range: Equatable, Sendable {
        public let start: TimeOfDay
        public let end: TimeOfDay
        public init(start: TimeOfDay, end: TimeOfDay) {
            self.start = start
            self.end = end
        }
    }

    public let weekdays: Set<Int>           // Calendar weekday: 1=Sunday..7=Saturday
    public let dayRange: Range
    public let lunch: Range?
    public let quietRanges: [Range]

    public init(
        weekdays: Set<Int>,
        dayRange: Range,
        lunch: Range? = nil,
        quietRanges: [Range] = []
    ) {
        self.weekdays = weekdays
        self.dayRange = dayRange
        self.lunch = lunch
        self.quietRanges = quietRanges
    }

    /// Returns true if `date` falls inside this workday window and is not in
    /// a lunch or quiet range.
    public func contains(_ date: Date, calendar: Calendar = .current) -> Bool {
        let weekday = calendar.component(.weekday, from: date)
        guard weekdays.contains(weekday) else { return false }
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        let secondsOfDay = (comps.hour ?? 0) * 3600 + (comps.minute ?? 0) * 60
        let dayStart = dayRange.start.secondsFromMidnight
        let dayEnd = dayRange.end.secondsFromMidnight
        guard secondsOfDay >= dayStart, secondsOfDay < dayEnd else { return false }
        if let lunch, secondsOfDay >= lunch.start.secondsFromMidnight, secondsOfDay < lunch.end.secondsFromMidnight {
            return false
        }
        for r in quietRanges where secondsOfDay >= r.start.secondsFromMidnight && secondsOfDay < r.end.secondsFromMidnight {
            return false
        }
        return true
    }

    /// Returns the next fire instant strictly after `after`, snapping to the
    /// cadence's boundary, that falls inside the workday window. Returns nil
    /// if no such instant is found within `searchDays` days (a safety bound).
    public func nextFireTime(
        after: Date,
        cadence: CheckInCadence,
        calendar: Calendar = .current,
        searchDays: Int = 14
    ) -> Date? {
        let interval = cadence.interval
        var candidate = nextBoundary(after: after, interval: interval, calendar: calendar)
        let limit = after.addingTimeInterval(Double(searchDays) * 86_400)
        while candidate <= limit {
            if contains(candidate, calendar: calendar) {
                return candidate
            }
            candidate = candidate.addingTimeInterval(interval)
        }
        return nil
    }

    /// First boundary > `after` aligned to `interval` from midnight.
    private func nextBoundary(after: Date, interval: TimeInterval, calendar: Calendar) -> Date {
        let startOfDay = calendar.startOfDay(for: after)
        let secondsSinceMidnight = after.timeIntervalSince(startOfDay)
        let intervalIndex = floor(secondsSinceMidnight / interval) + 1
        return startOfDay.addingTimeInterval(intervalIndex * interval)
    }
}
