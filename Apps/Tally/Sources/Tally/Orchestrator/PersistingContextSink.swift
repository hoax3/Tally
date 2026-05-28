import Foundation
import TallyKit
import TallyStore
import ContextObservers

/// Writes snapshots to the in-memory ring buffer and batches inserts to SQLite.
actor PersistingContextSink: ContextSnapshotSink {
    private let buffer: ContextRingBuffer
    private let repository: ContextSnapshotRepository
    private var pending: [ContextSnapshot] = []
    private var flushTask: Task<Void, Never>?

    init(buffer: ContextRingBuffer, repository: ContextSnapshotRepository) {
        self.buffer = buffer
        self.repository = repository
    }

    func append(_ snapshot: ContextSnapshot) async {
        await buffer.append(snapshot)
        pending.append(snapshot)
        scheduleFlush()
    }

    private func scheduleFlush() {
        guard flushTask == nil else { return }
        flushTask = Task {
            try? await Task.sleep(for: .seconds(60))
            await flush()
        }
    }

    func flush() async {
        flushTask?.cancel()
        flushTask = nil
        let batch = pending
        pending.removeAll()
        for snapshot in batch {
            try? await repository.insert(snapshot)
        }
    }
}
