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
    /// Harvest time_entry id, set after a successful export. Non-nil means
    /// the entry has already been pushed and should be skipped on re-export.
    public var harvestEntryID: Int64?
    public var harvestExportedAt: Date?
    /// Harvest project + task this entry was exported under, captured at
    /// export time so the History view can render them without re-fetching.
    public var harvestProjectID: Int64?
    public var harvestTaskID: Int64?
    public var harvestProjectName: String?
    public var harvestTaskName: String?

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
        updatedAt: Date,
        harvestEntryID: Int64? = nil,
        harvestExportedAt: Date? = nil,
        harvestProjectID: Int64? = nil,
        harvestTaskID: Int64? = nil,
        harvestProjectName: String? = nil,
        harvestTaskName: String? = nil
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
        self.harvestEntryID = harvestEntryID
        self.harvestExportedAt = harvestExportedAt
        self.harvestProjectID = harvestProjectID
        self.harvestTaskID = harvestTaskID
        self.harvestProjectName = harvestProjectName
        self.harvestTaskName = harvestTaskName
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
