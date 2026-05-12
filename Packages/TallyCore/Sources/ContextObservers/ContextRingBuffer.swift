import Foundation
import TallyKit

public actor ContextRingBuffer: ContextSnapshotSink {
    private var items: [ContextSnapshot] = []
    private let capacity: Int

    public init(capacity: Int = 60 * 24 * 7) {
        self.capacity = capacity
    }

    public func append(_ snapshot: ContextSnapshot) {
        items.append(snapshot)
        if items.count > capacity {
            items.removeFirst(items.count - capacity)
        }
    }

    public func snapshot() -> [ContextSnapshot] {
        items
    }

    public func snapshot(in range: Range<Date>) -> [ContextSnapshot] {
        items.filter { range.contains($0.capturedAt) }
    }

    public func clear() {
        items.removeAll()
    }
}
