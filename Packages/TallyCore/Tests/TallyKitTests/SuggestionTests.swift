import Testing
@testable import TallyKit

@Suite("Suggestion")
struct SuggestionTests {
    @Test("ranked() sorts by rank ascending")
    func rankedSortsByRankAscending() {
        let s = [
            Suggestion(text: "C", rank: 3, providerID: "p", rationale: nil),
            Suggestion(text: "A", rank: 1, providerID: "p", rationale: nil),
            Suggestion(text: "B", rank: 2, providerID: "p", rationale: nil),
        ]
        let sorted = Suggestion.ranked(s)
        #expect(sorted.map(\.text) == ["A", "B", "C"])
    }
}
