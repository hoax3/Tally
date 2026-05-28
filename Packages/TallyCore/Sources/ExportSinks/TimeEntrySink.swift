import Foundation
import TallyKit

/// Context passed when exporting an entry to an external billing platform.
public struct ExportContext: Sendable, Equatable {
    /// Dominant frontmost app during the entry's hour (from context snapshots).
    public let dominantFrontApp: String?

    public init(dominantFrontApp: String?) {
        self.dominantFrontApp = dominantFrontApp
    }
}

public struct ExportResult: Sendable, Equatable {
    public enum Outcome: Sendable, Equatable {
        case success(externalID: String)
        case failure(message: String)
        case skipped(reason: String)
    }

    public let entryID: UUID
    public let sinkID: String
    public let outcome: Outcome

    public init(entryID: UUID, sinkID: String, outcome: Outcome) {
        self.entryID = entryID
        self.sinkID = sinkID
        self.outcome = outcome
    }
}

/// Protocol for pushing confirmed time entries to external systems (Harvest, etc.).
public protocol TimeEntrySink: Sendable {
    var sinkID: String { get }
    func push(_ entry: TimeEntry, context: ExportContext) async -> ExportResult
}
