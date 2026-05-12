import Foundation

public struct AppSettings: Equatable, Codable, Sendable {
    public enum CheckInCadence: String, Codable, Sendable, CaseIterable {
        case everyHour, every30Min, custom
    }
    public enum Provider: String, Codable, Sendable, CaseIterable {
        case foundationModels, claude, openai, none
    }
    public enum PromptStyle: String, Codable, Sendable, CaseIterable {
        case terse, descriptive, verbatim
    }
    public enum Theme: String, Codable, Sendable, CaseIterable {
        case auto, dark, light
    }
    public enum SoundOption: String, Codable, Sendable, CaseIterable {
        case tick, chime, off
    }
    public enum CatchupPolicy: String, Codable, Sendable, CaseIterable {
        case ask, autoDraft, skip
    }
    public struct TimeOfDay: Equatable, Codable, Sendable {
        public var hour: Int
        public var minute: Int
        public init(hour: Int, minute: Int) {
            self.hour = hour
            self.minute = minute
        }
    }

    public var workdayWeekdays: Set<Int>
    public var workdayStart: TimeOfDay
    public var workdayEnd: TimeOfDay
    public var checkInCadence: CheckInCadence
    public var lunchStart: TimeOfDay?
    public var lunchEnd: TimeOfDay?
    public var catchupPolicy: CatchupPolicy
    public var morningBriefEnabled: Bool
    public var morningBriefAt: TimeOfDay
    public var provider: Provider
    public var suggestionCount: Int
    public var promptStyle: PromptStyle
    public var includeCalendarTitles: Bool
    public var includeWindowTitles: Bool
    public var theme: Theme
    public var sound: SoundOption
    public var useDynamicNotch: Bool
    public var launchAtLogin: Bool
    public var hasCompletedFirstRun: Bool

    public init() {
        workdayWeekdays = Set([2, 3, 4, 5, 6])
        workdayStart = .init(hour: 9, minute: 0)
        workdayEnd = .init(hour: 17, minute: 0)
        checkInCadence = .everyHour
        lunchStart = .init(hour: 12, minute: 0)
        lunchEnd = .init(hour: 13, minute: 0)
        catchupPolicy = .ask
        morningBriefEnabled = false
        morningBriefAt = .init(hour: 9, minute: 0)
        provider = .foundationModels
        suggestionCount = 3
        promptStyle = .terse
        includeCalendarTitles = true
        includeWindowTitles = false
        theme = .auto
        sound = .tick
        useDynamicNotch = true
        launchAtLogin = false
        hasCompletedFirstRun = false
    }
}
