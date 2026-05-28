import Foundation

/// Which composable blocks make up the morning brief. Persisted in
/// `AppSettings.morningBriefBlocks` as a `Set<MorningBriefBlock>`.
public enum MorningBriefBlock: String, Codable, CaseIterable, Sendable, Identifiable {
    case agenda
    case yesterday
    case focus

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .agenda:    return "Today's agenda"
        case .yesterday: return "Yesterday in numbers"
        case .focus:     return "Suggested focus"
        }
    }
}

/// Composed brief payload — empty blocks just render as not-present.
/// Designed so blocks can be built independently and any of them can fail
/// (e.g. an LLM timeout shouldn't block the rest of the brief).
public struct MorningBriefModel: Sendable, Equatable {
    public var dayLabel: String          // e.g. "Wednesday, May 27"
    public var agenda: AgendaBlock?
    public var yesterday: YesterdayBlock?
    public var focus: FocusBlock?

    public init(
        dayLabel: String,
        agenda: AgendaBlock? = nil,
        yesterday: YesterdayBlock? = nil,
        focus: FocusBlock? = nil
    ) {
        self.dayLabel = dayLabel
        self.agenda = agenda
        self.yesterday = yesterday
        self.focus = focus
    }

    /// True when none of the three blocks have any content — used so the
    /// presenter can show a friendly "nothing to brief" state instead of an
    /// empty card.
    public var isEmpty: Bool {
        agenda == nil && yesterday == nil && focus == nil
    }
}

extension MorningBriefModel {
    public struct AgendaBlock: Sendable, Equatable {
        public var items: [AgendaItem]
        public init(items: [AgendaItem]) { self.items = items }
    }

    public struct AgendaItem: Sendable, Equatable, Identifiable {
        public var id: String          // calendar event id
        public var title: String
        public var start: Date
        public var end: Date
        public init(id: String, title: String, start: Date, end: Date) {
            self.id = id
            self.title = title
            self.start = start
            self.end = end
        }
    }

    public struct YesterdayBlock: Sendable, Equatable {
        public var totalHours: Double
        public var confirmedCount: Int
        public var skippedCount: Int
        public var topEntries: [TimeEntry]
        public init(totalHours: Double, confirmedCount: Int, skippedCount: Int, topEntries: [TimeEntry]) {
            self.totalHours = totalHours
            self.confirmedCount = confirmedCount
            self.skippedCount = skippedCount
            self.topEntries = topEntries
        }
    }

    public struct FocusBlock: Sendable, Equatable {
        public var bullets: [String]   // 1–3 short LLM-generated bullets
        public var providerID: String  // for the privacy panel
        public init(bullets: [String], providerID: String) {
            self.bullets = bullets
            self.providerID = providerID
        }
    }
}
