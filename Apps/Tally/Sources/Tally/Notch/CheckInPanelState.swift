import Foundation
import Observation
import TallyKit

/// Observable model for the live notch check-in panel. Starts in `.loading`
/// while the orchestrator awaits the LLM; flips to `.ready` once the engine
/// returns. SwiftUI rebinds the notch card automatically when status changes.
@Observable
@MainActor
final class CheckInPanelState {
    enum Status: Equatable {
        case loading
        case ready(suggestions: [Suggestion])
        /// No calendar overlap and flat activity — skip LLM.
        case away
    }

    var status: Status = .loading

    init(status: Status = .loading) {
        self.status = status
    }
}
