import Foundation
import TallyKit

public protocol ContextObserver: Sendable {
    func start() async
    func stop() async
}

public protocol ContextSnapshotSink: Sendable {
    func append(_ snapshot: ContextSnapshot) async
}
