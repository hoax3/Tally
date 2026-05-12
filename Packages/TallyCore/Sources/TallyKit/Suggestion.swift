import Foundation

public struct Suggestion: Equatable, Hashable, Codable, Sendable {
    public let text: String
    public let rank: Int
    public let providerID: String
    public let rationale: String?

    public init(text: String, rank: Int, providerID: String, rationale: String?) {
        self.text = text
        self.rank = rank
        self.providerID = providerID
        self.rationale = rationale
    }

    public static func ranked(_ suggestions: [Suggestion]) -> [Suggestion] {
        suggestions.sorted { $0.rank < $1.rank }
    }
}
