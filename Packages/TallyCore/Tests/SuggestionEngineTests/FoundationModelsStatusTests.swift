import Testing
@testable import SuggestionEngine

@Suite("FoundationModelsStatus")
struct FoundationModelsStatusTests {
    @Test("current returns a defined availability state")
    func currentReturnsDefinedState() {
        let availability = FoundationModelsStatus.current()
        switch availability {
        case .available, .appleIntelligenceNotEnabled, .deviceNotEligible,
             .modelNotReady, .unavailable, .notSupportedOnPlatform:
            break
        }
    }
}
