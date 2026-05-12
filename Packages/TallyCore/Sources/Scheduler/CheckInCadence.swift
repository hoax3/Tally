import Foundation

public enum CheckInCadence: Equatable, Sendable {
    case everyHour
    case everyHalfHour
    case custom(TimeInterval)

    public var interval: TimeInterval {
        switch self {
        case .everyHour:        return 3600
        case .everyHalfHour:    return 1800
        case .custom(let s):    return max(60, s)
        }
    }
}
