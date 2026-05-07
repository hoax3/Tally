import Foundation

public protocol Clock: Sendable {
    func now() -> Date
}

public struct SystemClock: Clock {
    public init() {}
    public func now() -> Date { Date() }
}

public struct FixedClock: Clock {
    private let instant: Date
    public init(now: Date) { self.instant = now }
    public func now() -> Date { instant }
}
