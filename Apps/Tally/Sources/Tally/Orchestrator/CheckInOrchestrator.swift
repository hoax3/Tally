import Foundation
import TallyKit
import TallyStore
import ContextObservers
import SuggestionEngine

@MainActor
final class CheckInOrchestrator {
    private let ringBuffer: ContextRingBuffer
    private let calendarObserver: CalendarObserver
    /// Replaced live when the user changes provider in Settings.
    var suggestionEngine: SuggestionEngine
    private let presenter: NotchPresenter
    private let repository: TimeEntryRepository
    private let settingsStore: SettingsStore
    private let clock: any Clock

    init(
        ringBuffer: ContextRingBuffer,
        calendarObserver: CalendarObserver,
        suggestionEngine: SuggestionEngine,
        presenter: NotchPresenter,
        repository: TimeEntryRepository,
        settingsStore: SettingsStore,
        clock: any Clock = SystemClock()
    ) {
        self.ringBuffer = ringBuffer
        self.calendarObserver = calendarObserver
        self.suggestionEngine = suggestionEngine
        self.presenter = presenter
        self.repository = repository
        self.settingsStore = settingsStore
        self.clock = clock
    }

    /// Called by the Scheduler at each fire instant. `instant` is the top of
    /// the hour (or cadence boundary) that just ticked.
    ///
    /// - Parameter onResolved: Optional callback fired when the panel closes
    ///   for any reason (confirm / skip / dismiss / Escape). Used by the
    ///   catch-up controller to advance through the queue of missed hours.
    func performCheckIn(at instant: Date, onResolved: (() -> Void)? = nil) async {
        let hourStart = floorToHour(instant)
        let hourEnd = hourStart.addingTimeInterval(3600)

        let snapshots = await ringBuffer.snapshot(in: hourStart..<hourEnd)
        let events = calendarObserver.events(in: hourStart..<hourEnd)
        let window = ContextWindow(
            hourStart: hourStart,
            snapshots: snapshots,
            calendarEvents: events
        )

        let settings = settingsStore.settings
        let count = max(1, min(3, settings.suggestionCount))
        let style = mapStyle(settings.promptStyle)

        let suggestions: [Suggestion]
        do {
            suggestions = try await suggestionEngine.suggest(
                window: window,
                count: count,
                style: style,
                includeWindowTitles: settings.includeWindowTitles,
                includeCalendarTitles: settings.includeCalendarTitles
            )
        } catch {
            // Fall back to a free-text capture by presenting an empty suggestion list.
            suggestions = []
        }

        presenter.show(
            hourLabel: hourLabel(for: hourStart, end: hourEnd),
            suggestions: suggestions,
            onConfirm: { [weak self] selected in
                Task { [weak self] in await self?.persistConfirmed(selected, hourStart: hourStart) }
            },
            onSkip: { [weak self] in
                Task { [weak self] in await self?.persistSkipped(hourStart: hourStart) }
            },
            onClose: { onResolved?() }
        )
    }

    private func persistConfirmed(_ suggestion: Suggestion, hourStart: Date) async {
        let now = clock.now()
        let entry = TimeEntry(
            id: UUID(),
            hourStart: hourStart,
            hourEnd: hourStart.addingTimeInterval(3600),
            description: suggestion.text,
            status: .confirmed,
            source: .ai(providerID: suggestion.providerID, modelID: ""),
            billable: true,
            projectRef: nil,
            createdAt: now,
            updatedAt: now
        )
        try? await repository.upsert(entry)
    }

    private func persistSkipped(hourStart: Date) async {
        let now = clock.now()
        let entry = TimeEntry(
            id: UUID(),
            hourStart: hourStart,
            hourEnd: hourStart.addingTimeInterval(3600),
            description: "",
            status: .skipped,
            source: .userTyped,
            billable: false,
            projectRef: nil,
            createdAt: now,
            updatedAt: now
        )
        try? await repository.upsert(entry)
    }

    private func floorToHour(_ date: Date) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone.current
        let comps = calendar.dateComponents([.year, .month, .day, .hour], from: date)
        return calendar.date(from: comps) ?? date
    }

    private func hourLabel(for start: Date, end: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "h:mm"
        let suffixFormatter = DateFormatter()
        suffixFormatter.dateFormat = "a"
        return "\(f.string(from: start)) – \(f.string(from: end)) \(suffixFormatter.string(from: end))"
    }

    private func mapStyle(_ s: AppSettings.PromptStyle) -> PromptStyle {
        switch s {
        case .terse:        return .terse
        case .descriptive:  return .descriptive
        case .verbatim:     return .verbatim
        }
    }
}
