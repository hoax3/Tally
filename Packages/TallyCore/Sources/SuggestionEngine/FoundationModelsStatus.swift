import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

public enum FoundationModelsAvailability: Sendable, Equatable {
    case available
    case appleIntelligenceNotEnabled
    case deviceNotEligible
    case modelNotReady
    case unavailable(reason: String)
    case notSupportedOnPlatform
}

public enum FoundationModelsStatus {
    public static func current() -> FoundationModelsAvailability {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            return mapAvailability(SystemLanguageModel.default.availability)
        }
        return .notSupportedOnPlatform
        #else
        return .notSupportedOnPlatform
        #endif
    }

    #if canImport(FoundationModels)
    @available(macOS 26.0, *)
    private static func mapAvailability(
        _ availability: SystemLanguageModel.Availability
    ) -> FoundationModelsAvailability {
        switch availability {
        case .available:
            return .available
        case .unavailable(.appleIntelligenceNotEnabled):
            return .appleIntelligenceNotEnabled
        case .unavailable(.deviceNotEligible):
            return .deviceNotEligible
        case .unavailable(.modelNotReady):
            return .modelNotReady
        case .unavailable(let other):
            return .unavailable(reason: String(describing: other))
        @unknown default:
            return .unavailable(reason: String(describing: availability))
        }
    }
    #endif
}
