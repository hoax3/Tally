import AppKit
import Foundation
import TallyKit
import TallyStore
import ContextObservers
import SuggestionEngine

@MainActor
final class CheckInOrchestrator {
    private let ringBuffer: ContextRingBuffer
    private let contextRepository: ContextSnapshotRepository?
    private let calendarObserver: CalendarObserver
    var suggestionEngine: SuggestionEngine
    private let presenter: NotchPresenter
    private let repository: TimeEntryRepository
    private let settingsStore: SettingsStore
    private let prefetchCache: SuggestionPrefetchCache
    private let clock: any Clock
    private weak var harvestExport: HarvestExportCoordinator?

    init(
        ringBuffer: ContextRingBuffer,
        calendarObserver: CalendarObserver,
        suggestionEngine: SuggestionEngine,
        presenter: NotchPresenter,
        repository: TimeEntryRepository,
        settingsStore: SettingsStore,
        contextRepository: ContextSnapshotRepository? = nil,
        prefetchCache: SuggestionPrefetchCache = SuggestionPrefetchCache(),
        clock: any Clock = SystemClock(),
        harvestExport: HarvestExportCoordinator? = nil
    ) {
        self.ringBuffer = ringBuffer
        self.contextRepository = contextRepository
        self.calendarObserver = calendarObserver
        self.suggestionEngine = suggestionEngine
        self.presenter = presenter
        self.repository = repository
        self.settingsStore = settingsStore
        self.prefetchCache = prefetchCache
        self.clock = clock
        self.harvestExport = harvestExport
    }

    func invalidatePrefetchCache() {
        prefetchCache.invalidateAll()
    }

    /// T−2 min: warm suggestions before the top-of-hour panel opens.
    func prefetchCheckIn(at fireInstant: Date) async {
        let hourStart = floorToHour(fireInstant)
        let window = await buildContextWindow(hourStart: hourStart)
        guard !IdleHourDetector.isIdle(window: window) else { return }

        let settings = settingsStore.settings
        let count = max(1, min(3, settings.suggestionCount))
        do {
            let suggestions = try await suggestionEngine.suggest(
                window: window,
                count: count,
                style: mapStyle(settings.promptStyle),
                includeWindowTitles: settings.includeWindowTitles,
                includeCalendarTitles: settings.includeCalendarTitles
            )
            prefetchCache.store(hourStart: hourStart, suggestions: suggestions)
        } catch {
            print("[Tally] prefetch failed for \(hourStart): \(error)")
        }
    }

    func performCheckIn(at instant: Date, onResolved: (() -> Void)? = nil) async {
        let hourStart = floorToHour(instant)
        let hourEnd = hourStart.addingTimeInterval(3600)
        playCheckInSound()

        let window = await buildContextWindow(hourStart: hourStart)

        if IdleHourDetector.isIdle(window: window) {
            presentAwayPanel(hourStart: hourStart, hourEnd: hourEnd, onResolved: onResolved)
            return
        }

        let state = CheckInPanelState(status: .loading)
        if let cached = prefetchCache.take(hourStart: hourStart) {
            state.status = .ready(suggestions: cached)
        }

        presenter.show(
            hourLabel: hourLabel(for: hourStart, end: hourEnd),
            state: state,
            onConfirm: { [weak self] selected in
                Task { [weak self] in await self?.persistConfirmed(selected, hourStart: hourStart) }
            },
            onSkip: { [weak self] in
                Task { [weak self] in await self?.persistSkipped(hourStart: hourStart) }
            },
            onDraft: { [weak self] suggestion in
                Task { [weak self] in
                    await self?.persistDraft(
                        hourStart: hourStart,
                        description: suggestion?.text ?? ""
                    )
                }
            },
            onEscape: {},
            onClose: { onResolved?() }
        )

        if case .ready = state.status { return }

        let settings = settingsStore.settings
        let count = max(1, min(3, settings.suggestionCount))
        let suggestions: [Suggestion]
        do {
            suggestions = try await suggestionEngine.suggest(
                window: window,
                count: count,
                style: mapStyle(settings.promptStyle),
                includeWindowTitles: settings.includeWindowTitles,
                includeCalendarTitles: settings.includeCalendarTitles
            )
        } catch {
            suggestions = []
        }
        state.status = .ready(suggestions: suggestions)
    }

    func draftAndPersist(at instant: Date) async {
        let hourStart = floorToHour(instant)
        let window = await buildContextWindow(hourStart: hourStart)
        let settings = settingsStore.settings
        let style = mapStyle(settings.promptStyle)

        do {
            let suggestions = try await suggestionEngine.suggest(
                window: window,
                count: 1,
                style: style,
                includeWindowTitles: settings.includeWindowTitles,
                includeCalendarTitles: settings.includeCalendarTitles
            )
            if let top = suggestions.first {
                await persistConfirmed(top, hourStart: hourStart)
                return
            }
        } catch {
            print("[Tally] draftAndPersist: engine failed for \(hourStart) — \(error)")
        }
        await persistSkipped(hourStart: hourStart)
    }

    private func presentAwayPanel(
        hourStart: Date,
        hourEnd: Date,
        onResolved: (() -> Void)?
    ) {
        let state = CheckInPanelState(status: .away)
        presenter.show(
            hourLabel: hourLabel(for: hourStart, end: hourEnd),
            state: state,
            onConfirm: { [weak self] suggestion in
                Task { [weak self] in await self?.persistConfirmed(suggestion, hourStart: hourStart) }
            },
            onSkip: { [weak self] in
                Task { [weak self] in await self?.persistSkipped(hourStart: hourStart) }
            },
            onDraft: { _ in },
            onEscape: {},
            onClose: { onResolved?() }
        )
    }

    private func buildContextWindow(hourStart: Date) async -> ContextWindow {
        let hourEnd = hourStart.addingTimeInterval(3600)
        var snapshots = await ringBuffer.snapshot(in: hourStart..<hourEnd)
        if snapshots.isEmpty, let contextRepository {
            snapshots = (try? await contextRepository.fetch(in: hourStart..<hourEnd)) ?? []
        }
        let events = calendarObserver.events(in: hourStart..<hourEnd)
        return ContextWindow(hourStart: hourStart, snapshots: snapshots, calendarEvents: events)
    }

    func persistDraft(hourStart: Date, description: String) async {
        let now = clock.now()
        let entry = TimeEntry(
            id: UUID(),
            hourStart: hourStart,
            hourEnd: hourStart.addingTimeInterval(3600),
            description: description,
            status: .draft,
            source: .userTyped,
            billable: true,
            projectRef: nil,
            createdAt: now,
            updatedAt: now
        )
        try? await repository.upsert(entry)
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
        await harvestExport?.enqueueConfirmedEntry(entry, hourStart: hourStart)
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

    private func playCheckInSound() {
        let name: NSSound.Name?
        switch settingsStore.settings.sound {
        case .tick:  name = NSSound.Name("Tink")
        case .chime: name = NSSound.Name("Glass")
        case .off:   name = nil
        }
        guard let name, let sound = NSSound(named: name) else { return }
        sound.play()
    }

    private func mapStyle(_ s: AppSettings.PromptStyle) -> PromptStyle {
        switch s {
        case .terse:        return .terse
        case .descriptive:  return .descriptive
        case .verbatim:     return .verbatim
        }
    }
}
