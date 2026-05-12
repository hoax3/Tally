import Foundation

public struct ContextSnapshot: Equatable, Hashable, Codable, Sendable {
    public let capturedAt: Date
    public let frontApp: String
    public let windowTitle: String?
    public let calendarEventID: String?

    public init(
        capturedAt: Date,
        frontApp: String,
        windowTitle: String?,
        calendarEventID: String?
    ) {
        self.capturedAt = capturedAt
        self.frontApp = frontApp
        self.windowTitle = windowTitle
        self.calendarEventID = calendarEventID
    }
}
