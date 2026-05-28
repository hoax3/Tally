import Foundation
import TallyKit
import TallyStore
import ExportSinks
import ContextObservers

/// Auto-push confirmed entries to Harvest with mapping rules and retry/backoff.
@MainActor
final class HarvestExportCoordinator {
    private let settingsStore: SettingsStore
    private let repository: TimeEntryRepository
    private let keychain: KeychainStore
    private let ringBuffer: ContextRingBuffer

    private var pending: [PendingJob] = []
    private var syncIssueCount = 0
    private var processing = false

    var onSyncIssueCountChange: ((Int) -> Void)?

    private struct PendingJob {
        let entry: TimeEntry
        let dominantFrontApp: String?
        var attempt: Int
    }

    init(
        settingsStore: SettingsStore,
        repository: TimeEntryRepository,
        keychain: KeychainStore,
        ringBuffer: ContextRingBuffer
    ) {
        self.settingsStore = settingsStore
        self.repository = repository
        self.keychain = keychain
        self.ringBuffer = ringBuffer
    }

    var isConfigured: Bool {
        let s = settingsStore.settings
        let pat = (try? keychain.get(HarvestClient.patKeychainKey)) ?? ""
        return !pat.isEmpty && !s.harvestAccountID.isEmpty
    }

    func enqueueConfirmedEntry(_ entry: TimeEntry, hourStart: Date) async {
        guard settingsStore.settings.harvestAutoPushEnabled, isConfigured else { return }
        guard entry.status == .confirmed, entry.harvestEntryID == nil else { return }
        let hourEnd = hourStart.addingTimeInterval(3600)
        let app = await dominantApp(in: hourStart..<hourEnd)
        pending.append(PendingJob(entry: entry, dominantFrontApp: app, attempt: 0))
        await processQueue()
    }

    func retrySyncIssues() {
        Task { await processQueue() }
    }

    private func dominantApp(in range: Range<Date>) async -> String? {
        let snapshots = await ringBuffer.snapshot(in: range)
        let grouped = Dictionary(grouping: snapshots, by: \.frontApp)
        return grouped.max(by: { $0.value.count < $1.value.count })?.key
    }

    private func processQueue() async {
        guard !processing else { return }
        processing = true
        defer { processing = false }

        while !pending.isEmpty {
            var job = pending.removeFirst()
            let settings = settingsStore.settings
            let pat = (try? keychain.get(HarvestClient.patKeychainKey)) ?? ""
            guard !pat.isEmpty else { break }

            guard let assignment = HarvestMappingEngine.resolve(
                dominantFrontApp: job.dominantFrontApp,
                rules: settings.harvestMappingRules,
                defaultProjectID: settings.harvestDefaultProjectID,
                defaultTaskID: settings.harvestDefaultTaskID,
                defaultProjectName: settings.harvestDefaultProjectName,
                defaultTaskName: settings.harvestDefaultTaskName
            ) else {
                recordSyncFailure()
                continue
            }

            let client = HarvestClient(
                token: pat,
                accountID: settings.harvestAccountID,
                contactEmail: settings.harvestContactEmail
            )
            let sink = HarvestSink(client: client, assignment: assignment)
            let result = await sink.push(job.entry, context: ExportContext(dominantFrontApp: job.dominantFrontApp))

            switch result.outcome {
            case .success(let externalID):
                if let harvestID = Int64(externalID) {
                    try? await repository.markExported(
                        id: job.entry.id,
                        harvestEntryID: harvestID,
                        projectID: assignment.projectID,
                        taskID: assignment.taskID,
                        projectName: assignment.projectName,
                        taskName: assignment.taskName,
                        at: Date()
                    )
                }
                clearSyncFailureIfNeeded()
            case .failure:
                job.attempt += 1
                if job.attempt < 4 {
                    pending.append(job)
                    let delay = pow(2.0, Double(job.attempt))
                    try? await Task.sleep(for: .seconds(delay))
                    recordSyncFailure()
                } else {
                    recordSyncFailure()
                }
            case .skipped:
                break
            }
        }
    }

    private func recordSyncFailure() {
        syncIssueCount += 1
        onSyncIssueCountChange?(syncIssueCount)
    }

    private func clearSyncFailureIfNeeded() {
        if syncIssueCount > 0 {
            syncIssueCount = max(0, syncIssueCount - 1)
            onSyncIssueCountChange?(syncIssueCount)
        }
    }
}
