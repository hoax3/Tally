import Foundation
import TallyStore

/// Prunes old context snapshots from SQLite on a daily interval.
@MainActor
final class ContextMaintenance {
    private let repository: ContextSnapshotRepository
    private var task: Task<Void, Never>?
    private let retentionDays: Int

    init(repository: ContextSnapshotRepository, retentionDays: Int = 7) {
        self.repository = repository
        self.retentionDays = retentionDays
    }

    func start() {
        task?.cancel()
        task = Task { [weak self] in
            await self?.pruneOnce()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(86_400))
                if Task.isCancelled { return }
                await self?.pruneOnce()
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    private func pruneOnce() async {
        let cutoff = Calendar.current.date(byAdding: .day, value: -retentionDays, to: Date()) ?? Date()
        try? await repository.pruneOlderThan(cutoff)
    }
}
