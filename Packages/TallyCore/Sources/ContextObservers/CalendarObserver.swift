import Foundation
import EventKit
import OSLog
import TallyKit

public final class CalendarObserver: @unchecked Sendable {
    public enum AuthorizationState {
        case notDetermined
        case authorized
        case denied
    }

    private static let log = Logger(subsystem: "ai.tally.app", category: "CalendarObserver")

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

    public var rawAuthorizationStatusDescription: String {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .notDetermined: return "notDetermined"
        case .restricted:    return "restricted"
        case .denied:        return "denied"
        case .fullAccess:    return "fullAccess"
        case .writeOnly:     return "writeOnly"
        case .authorized:    return "authorized (deprecated)"
        @unknown default:    return "unknown(\(EKEventStore.authorizationStatus(for: .event).rawValue))"
        }
    }

    public func requestAccess() async throws -> Bool {
        let before = rawAuthorizationStatusDescription
        Self.log.info("requestFullAccessToEvents: status before = \(before, privacy: .public)")
        print("[Tally] CalendarObserver.requestAccess starting; status before = \(before)")
        do {
            let granted = try await store.requestFullAccessToEvents()
            let after = rawAuthorizationStatusDescription
            Self.log.info("requestFullAccessToEvents returned \(granted, privacy: .public); status after = \(after, privacy: .public)")
            print("[Tally] CalendarObserver.requestAccess returned \(granted); status after = \(after)")
            return granted
        } catch {
            Self.log.error("requestFullAccessToEvents threw: \(String(describing: error), privacy: .public)")
            print("[Tally] CalendarObserver.requestAccess threw: \(error)")
            throw error
        }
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
