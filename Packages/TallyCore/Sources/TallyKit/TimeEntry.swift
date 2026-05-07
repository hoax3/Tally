import Foundation

public struct TimeEntry: Equatable, Hashable, Codable, Sendable, Identifiable {
    public enum Status: String, Codable, Sendable {
        case draft
        case confirmed
        case skipped
        case edited
    }

    public enum Source: Equatable, Hashable, Codable, Sendable {
        case ai(providerID: String, modelID: String)
        case userTyped
        case calendarImported
    }

    public let id: UUID
    public let hourStart: Date
    public let hourEnd: Date
    public var description: String
    public var status: Status
    public var source: Source
    public var billable: Bool
    public var projectRef: ProjectRef?
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID,
        hourStart: Date,
        hourEnd: Date,
        description: String,
        status: Status,
        source: Source,
        billable: Bool,
        projectRef: ProjectRef?,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.id = id
        self.hourStart = hourStart
        self.hourEnd = hourEnd
        self.description = description
        self.status = status
        self.source = source
        self.billable = billable
        self.projectRef = projectRef
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public static func draft(
        hourStart: Date,
        description: String,
        clock: any Clock = SystemClock(),
        id: UUID = UUID()
    ) -> TimeEntry {
        let now = clock.now()
        return TimeEntry(
            id: id,
            hourStart: hourStart,
            hourEnd: hourStart.addingTimeInterval(3600),
            description: description,
            status: .draft,
            source: .userTyped,
            billable: true,
            projectRef: nil,
            createdAt: now,
            updatedAt: now
        )
    }
}

// Temporary: full impl in ProjectRef.swift
public struct ProjectRef: Equatable, Hashable, Codable, Sendable {
    public let sinkID: String
    public let externalProjectID: String
    public let displayName: String
    public init(sinkID: String, externalProjectID: String, displayName: String) {
        self.sinkID = sinkID
        self.externalProjectID = externalProjectID
        self.displayName = displayName
    }
}
