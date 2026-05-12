import Foundation

public struct ProjectRef: Equatable, Hashable, Codable, Sendable {
    public let sinkID: String
    public let externalProjectID: String
    public let displayName: String

    public init(sinkID: String, externalProjectID: String, displayName: String) {
        self.sinkID = sinkID
        self.externalProjectID = externalProjectID
        self.displayName = displayName
    }
}
