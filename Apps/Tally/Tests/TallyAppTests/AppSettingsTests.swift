import Testing
import Foundation
import TallyKit
@testable import Tally

@Suite("AppSettings")
struct AppSettingsTests {
    @Test("default settings have sensible weekday workday")
    func defaultsLookSane() {
        let s = AppSettings()
        #expect(s.workdayStart.hour == 9)
        #expect(s.workdayEnd.hour == 17)
        #expect(s.workdayWeekdays == Set([2, 3, 4, 5, 6]))
        #expect(s.checkInCadence == .everyHour)
        #expect(s.provider == .foundationModels)
        #expect(s.suggestionCount == 3)
        #expect(s.hasCompletedFirstRun == false)
    }

    @Test("default morningBriefBlocks contains all three blocks")
    func defaultBriefBlocksAllEnabled() {
        let s = AppSettings()
        #expect(s.morningBriefBlocks == Set(MorningBriefBlock.allCases))
    }

    @Test("Codable round-trip preserves all fields")
    func codableRoundTrip() throws {
        var s = AppSettings()
        s.provider = .claude
        s.suggestionCount = 2
        s.hasCompletedFirstRun = true
        let data = try JSONEncoder().encode(s)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)
        #expect(decoded == s)
    }

    @Test("Codable round-trip preserves a custom morningBriefBlocks subset")
    func codableRoundTripBriefBlocks() throws {
        var s = AppSettings()
        s.morningBriefBlocks = [.yesterday]
        let data = try JSONEncoder().encode(s)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)
        #expect(decoded.morningBriefBlocks == [.yesterday])
    }
}
