import Foundation
import TallyKit
import ExportSinks

/// `TimeEntrySink` implementation for Harvest (PAT auth via `HarvestClient`).
struct HarvestSink: TimeEntrySink {
    let sinkID = "harvest"
    private let client: HarvestClient
    private let assignment: HarvestAssignment

    init(client: HarvestClient, assignment: HarvestAssignment) {
        self.client = client
        self.assignment = assignment
    }

    func push(_ entry: TimeEntry, context: ExportContext) async -> ExportResult {
        guard entry.status == .confirmed else {
            return ExportResult(entryID: entry.id, sinkID: sinkID, outcome: .skipped(reason: "not confirmed"))
        }
        guard entry.harvestEntryID == nil else {
            return ExportResult(entryID: entry.id, sinkID: sinkID, outcome: .skipped(reason: "already exported"))
        }
        let result = await client.push(entry, projectID: assignment.projectID, taskID: assignment.taskID)
        switch result.outcome {
        case .success(let harvestID):
            return ExportResult(
                entryID: entry.id,
                sinkID: sinkID,
                outcome: .success(externalID: String(harvestID))
            )
        case .failure(let err):
            return ExportResult(entryID: entry.id, sinkID: sinkID, outcome: .failure(message: err.description))
        }
    }
}
