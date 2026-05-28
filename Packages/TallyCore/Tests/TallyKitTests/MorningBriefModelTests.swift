import Testing
import Foundation
@testable import TallyKit

@Suite("MorningBriefModel")
struct MorningBriefModelTests {
    @Test("isEmpty returns true when all three blocks are nil")
    func emptyWhenAllNil() {
        let m = MorningBriefModel(dayLabel: "Wednesday, May 27")
        #expect(m.isEmpty)
    }

    @Test("isEmpty returns false when any block is non-nil")
    func nonEmptyWhenAnyBlockPresent() {
        let withAgenda = MorningBriefModel(
            dayLabel: "Wed",
            agenda: .init(items: [])
        )
        let withYesterday = MorningBriefModel(
            dayLabel: "Wed",
            yesterday: .init(totalHours: 0, confirmedCount: 0, skippedCount: 0, topEntries: [])
        )
        let withFocus = MorningBriefModel(
            dayLabel: "Wed",
            focus: .init(bullets: ["Ship 3A"], providerID: "test")
        )
        #expect(withAgenda.isEmpty == false)
        #expect(withYesterday.isEmpty == false)
        #expect(withFocus.isEmpty == false)
    }

    @Test("MorningBriefBlock encodes as raw string")
    func blockCodable() throws {
        let blocks: [MorningBriefBlock] = [.agenda, .yesterday]
        let data = try JSONEncoder().encode(blocks)
        let decoded = try JSONDecoder().decode([MorningBriefBlock].self, from: data)
        #expect(decoded == blocks)
    }

    @Test("MorningBriefBlock allCases includes all three blocks")
    func blockAllCases() {
        #expect(MorningBriefBlock.allCases == [.agenda, .yesterday, .focus])
    }

    @Test("AgendaItem preserves time range")
    func agendaItemRange() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let end = start.addingTimeInterval(1800)
        let item = MorningBriefModel.AgendaItem(
            id: "evt-1", title: "Sprint planning", start: start, end: end
        )
        #expect(item.start == start)
        #expect(item.end == end)
        #expect(item.id == "evt-1")
    }
}
