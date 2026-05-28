import Foundation
import Observation

@Observable
@MainActor
final class HistoryRefreshTrigger {
    var generation: Int = 0

    func bump() {
        generation += 1
    }
}
