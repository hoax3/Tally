import Testing
import Foundation
@testable import TallyKit

@Suite("Clock")
struct ClockTests {
    @Test("FixedClock returns the configured instant")
    func fixedClockReturnsConfiguredInstant() {
        let instant = Date(timeIntervalSince1970: 1_700_000_000)
        let clock = FixedClock(now: instant)
        #expect(clock.now() == instant)
        #expect(clock.now() == instant) // stable across calls
    }

    @Test("SystemClock returns a recent date")
    func systemClockReturnsRecentDate() {
        let clock = SystemClock()
        let before = Date()
        let now = clock.now()
        let after = Date()
        #expect(now >= before)
        #expect(now <= after)
    }
}
