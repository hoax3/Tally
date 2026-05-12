import Foundation
import EventKit
import TallyKit

public final class CalendarObserver: @unchecked Sendable {
    public enum AuthorizationState {
        case notDetermined
        case authorized
        case denied
    }

    private let store: EKEventStore

    public init(store: EKEventStore = EKEventStore()) {
        self.store = store
    }

    public var authorizationState: AuthorizationState {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .notDetermined: .notDetermined
        case .fullAccess, .writeOnly: .authorized
        default: .denied
        }
    }

    public func requestAccess() async throws -> Bool {
        try await store.requestFullAccessToEvents()
    }

    public func events(in range: Range<Date>) -> [CalendarEventLite] {
        guard authorizationState == .authorized else { return [] }
        let predicate = store.predicateForEvents(
            withStart: range.lowerBound,
            end: range.upperBound,
            calendars: nil
        )
        let events = store.events(matching: predicate)
        return Self.mapEvents(events)
    }

    public static func mapEvents(_ events: [EKEvent]) -> [CalendarEventLite] {
        events.map { event in
            let attendees = (event.attendees ?? []).compactMap { participant -> String? in
                participant.url.absoluteString.replacingOccurrences(of: "mailto:", with: "")
            }
            return CalendarEventLite(
                id: event.eventIdentifier ?? UUID().uuidString,
                title: event.title ?? "",
                attendees: attendees,
                notes: event.notes,
                start: event.startDate,
                end: event.endDate
            )
        }
    }
}
