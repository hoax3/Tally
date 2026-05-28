import Testing
import Foundation
@testable import Scheduler

@Suite("Scheduler prefetch")
struct SchedulerPrefetchTests {
    @Test("prefetch lead time is two minutes")
    func prefetchLeadTime() {
        #expect(Scheduler.prefetchLeadTime == 120)
    }
}
