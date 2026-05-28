import Foundation
import TallyKit

/// In-memory cache of prefetched suggestions keyed by hour start.
@MainActor
final class SuggestionPrefetchCache {
    private var entries: [Date: [Suggestion]] = [:]

    func store(hourStart: Date, suggestions: [Suggestion]) {
        entries[floorToHour(hourStart)] = suggestions
    }

    func take(hourStart: Date) -> [Suggestion]? {
        entries.removeValue(forKey: floorToHour(hourStart))
    }

    func invalidateAll() {
        entries.removeAll()
    }

    private func floorToHour(_ date: Date) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone.current
        let comps = calendar.dateComponents([.year, .month, .day, .hour], from: date)
        return calendar.date(from: comps) ?? date
    }
}
