import Testing
import Foundation
import TallyKit
import TallyTesting
@testable import ContextObservers

@Suite("ContextRingBuffer")
struct ContextRingBufferTests {
    @Test("append + snapshot returns inserted items in order")
    func appendThenSnapshot() async {
        let buffer = ContextRingBuffer(capacity: 5)
        let h0 = Fixtures.hourStart()
        await buffer.append(Fixtures.snapshot(at: h0, frontApp: "A"))
        await buffer.append(Fixtures.snapshot(at: h0.addingTimeInterval(60), frontApp: "B"))
        let snaps = await buffer.snapshot()
        #expect(snaps.map(\.frontApp) == ["A", "B"])
    }

    @Test("append beyond capacity drops oldest")
    func appendBeyondCapacityDropsOldest() async {
        let buffer = ContextRingBuffer(capacity: 3)
        for i in 0..<5 {
            await buffer.append(Fixtures.snapshot(at: Fixtures.hourStart().addingTimeInterval(TimeInterval(i) * 60), frontApp: "App-\(i)"))
        }
        let snaps = await buffer.snapshot()
        #expect(snaps.map(\.frontApp) == ["App-2", "App-3", "App-4"])
    }

    @Test("snapshotInRange filters by capturedAt")
    func snapshotInRangeFilters() async {
        let buffer = ContextRingBuffer(capacity: 100)
        let h0 = Fixtures.hourStart()
        for i in 0..<5 {
            await buffer.append(Fixtures.snapshot(at: h0.addingTimeInterval(TimeInterval(i) * 600), frontApp: "App-\(i)"))
        }
        let filtered = await buffer.snapshot(in: h0.addingTimeInterval(600)..<h0.addingTimeInterval(1800))
        #expect(filtered.map(\.frontApp) == ["App-1", "App-2"])
    }
}
