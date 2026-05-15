import Foundation

public struct AppSettings: Equatable, Codable, Sendable {
    public enum CheckInCadence: String, Codable, Sendable, CaseIterable {
        case everyHour, every30Min, custom
    }
    public enum Provider: String, Codable, Sendable, CaseIterable {
        case foundationModels, claude, openai, ollama, none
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
    public var ollamaModel: String
    public var ollamaEndpoint: String
    // Harvest integration (Phase 2). PAT is stored in the keychain, never here.
    public var harvestAccountID: String
    public var harvestDefaultProjectID: String
    public var harvestDefaultTaskID: String
    public var harvestContactEmail: String  // for User-Agent header, per Harvest API requirements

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
        ollamaModel = "gemma4"
        ollamaEndpoint = "http://localhost:11434/api/chat"
        harvestAccountID = ""
        harvestDefaultProjectID = ""
        harvestDefaultTaskID = ""
        harvestContactEmail = ""
    }

    // Custom decoder so new fields added in later versions don't break decoding
    // of older persisted JSON. Missing keys fall back to defaults.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings()
        self.workdayWeekdays = try c.decodeIfPresent(Set<Int>.self, forKey: .workdayWeekdays) ?? d.workdayWeekdays
        self.workdayStart = try c.decodeIfPresent(TimeOfDay.self, forKey: .workdayStart) ?? d.workdayStart
        self.workdayEnd = try c.decodeIfPresent(TimeOfDay.self, forKey: .workdayEnd) ?? d.workdayEnd
        self.checkInCadence = try c.decodeIfPresent(CheckInCadence.self, forKey: .checkInCadence) ?? d.checkInCadence
        self.lunchStart = try c.decodeIfPresent(TimeOfDay.self, forKey: .lunchStart)
        self.lunchEnd = try c.decodeIfPresent(TimeOfDay.self, forKey: .lunchEnd)
        self.catchupPolicy = try c.decodeIfPresent(CatchupPolicy.self, forKey: .catchupPolicy) ?? d.catchupPolicy
        self.morningBriefEnabled = try c.decodeIfPresent(Bool.self, forKey: .morningBriefEnabled) ?? d.morningBriefEnabled
        self.morningBriefAt = try c.decodeIfPresent(TimeOfDay.self, forKey: .morningBriefAt) ?? d.morningBriefAt
        self.provider = try c.decodeIfPresent(Provider.self, forKey: .provider) ?? d.provider
        self.suggestionCount = try c.decodeIfPresent(Int.self, forKey: .suggestionCount) ?? d.suggestionCount
        self.promptStyle = try c.decodeIfPresent(PromptStyle.self, forKey: .promptStyle) ?? d.promptStyle
        self.includeCalendarTitles = try c.decodeIfPresent(Bool.self, forKey: .includeCalendarTitles) ?? d.includeCalendarTitles
        self.includeWindowTitles = try c.decodeIfPresent(Bool.self, forKey: .includeWindowTitles) ?? d.includeWindowTitles
        self.theme = try c.decodeIfPresent(Theme.self, forKey: .theme) ?? d.theme
        self.sound = try c.decodeIfPresent(SoundOption.self, forKey: .sound) ?? d.sound
        self.useDynamicNotch = try c.decodeIfPresent(Bool.self, forKey: .useDynamicNotch) ?? d.useDynamicNotch
        self.launchAtLogin = try c.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? d.launchAtLogin
        self.hasCompletedFirstRun = try c.decodeIfPresent(Bool.self, forKey: .hasCompletedFirstRun) ?? d.hasCompletedFirstRun
        self.ollamaModel = try c.decodeIfPresent(String.self, forKey: .ollamaModel) ?? d.ollamaModel
        self.ollamaEndpoint = try c.decodeIfPresent(String.self, forKey: .ollamaEndpoint) ?? d.ollamaEndpoint
        self.harvestAccountID = try c.decodeIfPresent(String.self, forKey: .harvestAccountID) ?? d.harvestAccountID
        self.harvestDefaultProjectID = try c.decodeIfPresent(String.self, forKey: .harvestDefaultProjectID) ?? d.harvestDefaultProjectID
        self.harvestDefaultTaskID = try c.decodeIfPresent(String.self, forKey: .harvestDefaultTaskID) ?? d.harvestDefaultTaskID
        self.harvestContactEmail = try c.decodeIfPresent(String.self, forKey: .harvestContactEmail) ?? d.harvestContactEmail
    }
}
