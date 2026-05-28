import Foundation
import TallyKit
import TallyStore
import ContextObservers
import SuggestionEngine

/// Background runner that fires once per workday at the user's configured
/// `morningBriefAt` time, presenting a composable summary (agenda /
/// yesterday / focus) of the previous workday and today's plan. Survives
/// across launches via a UserDefaults "last fired on" marker.
@MainActor
final class MorningBriefRunner {
    private let settingsStore: SettingsStore
    private let repository: TimeEntryRepository
    private let presenter: NotchPresenter
    private let calendarObserver: CalendarObserver?
    private let suggestionEngine: SuggestionEngine?

    private var task: Task<Void, Never>?

    /// Called when the user picks "Open History" on the brief card.
    var onOpenHistory: (() -> Void)?

    private static let lastFiredKey = "tally.morningBrief.lastFiredOn.v1"

    init(
        settingsStore: SettingsStore,
        repository: TimeEntryRepository,
        presenter: NotchPresenter,
        calendarObserver: CalendarObserver? = nil,
        suggestionEngine: SuggestionEngine? = nil
    ) {
        self.settingsStore = settingsStore
        self.repository = repository
        self.presenter = presenter
        self.calendarObserver = calendarObserver
        self.suggestionEngine = suggestionEngine
    }

    func start() {
        task?.cancel()
        task = Task { [weak self] in
            await self?.loop()
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    /// Force the brief to present right now, ignoring schedule + once-per-day
    /// gating. Used by the menubar "Trigger Morning Brief Now" item for testing.
    func triggerManually() async {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        isManualTrigger = true
        defer { isManualTrigger = false }
        await present(referenceDay: today, settings: settingsStore.settings)
    }

    private func loop() async {
        while !Task.isCancelled {
            let now = Date()
            guard let nextFire = Self.nextFireTime(
                after: now,
                settings: settingsStore.settings,
                lastFired: lastFiredDate(),
                calendar: .current
            ) else {
                // Brief disabled or no workdays — sleep an hour and re-check
                // in case settings change.
                try? await Task.sleep(for: .seconds(3600))
                continue
            }
            let delay = max(1, nextFire.timeIntervalSince(now))
            try? await Task.sleep(for: .seconds(delay))
            if Task.isCancelled { return }
            await fireNow()
        }
    }

    /// Persist the firing marker and present, without the schedule checks
    /// (those were already vetted by nextFireTime).
    private func fireNow() async {
        let now = Date()
        let settings = settingsStore.settings
        guard settings.morningBriefEnabled else { return }
        // Last-mile safety: don't double-fire if we somehow woke up twice for
        // the same day (e.g. wake-from-sleep races).
        if let last = lastFiredDate(),
           Calendar.current.isDate(last, inSameDayAs: now) {
            return
        }
        UserDefaults.standard.set(now, forKey: Self.lastFiredKey)
        let today = Calendar.current.startOfDay(for: now)
        await present(referenceDay: today, settings: settings)
    }

    private func lastFiredDate() -> Date? {
        UserDefaults.standard.object(forKey: Self.lastFiredKey) as? Date
    }

    /// Compute when the next brief should fire given current settings and
    /// the last-fired marker. Returns `nil` if briefing is disabled or no
    /// workdays are configured. Tested in isolation — no dependency on
    /// MainActor state.
    nonisolated static func nextFireTime(
        after now: Date,
        settings: AppSettings,
        lastFired: Date?,
        calendar: Calendar
    ) -> Date? {
        guard settings.morningBriefEnabled else { return nil }
        guard !settings.workdayWeekdays.isEmpty else { return nil }

        let brief = settings.morningBriefAt
        let firedToday: (Date) -> Bool = { day in
            guard let last = lastFired else { return false }
            return calendar.isDate(last, inSameDayAs: day)
        }

        // 1. If today is a workday and the brief moment is still in the
        //    future, schedule for today. Otherwise (past-due or already
        //    fired) we wait until the next workday — never surprise-fire
        //    the brief just because the user opened the app late or toggled
        //    the setting mid-day.
        let today = calendar.startOfDay(for: now)
        let todayWeekday = calendar.component(.weekday, from: today)
        if settings.workdayWeekdays.contains(todayWeekday), !firedToday(today) {
            let todayBrief = calendar.date(
                bySettingHour: brief.hour,
                minute: brief.minute,
                second: 0,
                of: today
            ) ?? today
            if todayBrief > now {
                return todayBrief
            }
            // Past-due: fall through to walking forward to next workday.
        }

        // 2. Walk forward up to 7 days to find the next workday.
        var day = today
        for _ in 0..<7 {
            day = calendar.date(byAdding: .day, value: 1, to: day) ?? day
            let weekday = calendar.component(.weekday, from: day)
            if settings.workdayWeekdays.contains(weekday) {
                return calendar.date(
                    bySettingHour: brief.hour,
                    minute: brief.minute,
                    second: 0,
                    of: day
                ) ?? day
            }
        }
        return nil
    }

    private func present(referenceDay today: Date, settings: AppSettings) async {
        let composer = MorningBriefComposer(
            repository: repository,
            calendarObserver: calendarObserver,
            suggestionEngine: suggestionEngine
        )
        let model = await composer.compose(
            referenceDay: today,
            blocks: settings.morningBriefBlocks,
            workdayWeekdays: settings.workdayWeekdays
        )
        // Empty brief (no enabled block had any data) — silently skip so we
        // don't show a card with just the header. Manual triggers via the
        // menubar still get the empty-state card; only the scheduled path
        // suppresses it.
        guard !model.isEmpty || isManualTrigger else { return }
        presenter.showMorningBrief(
            model: model,
            onOpenHistory: { [weak self] in self?.onOpenHistory?() }
        )
    }

    private var isManualTrigger: Bool = false

    /// Walks back from `from` (exclusive) until a workday weekday is found.
    /// Capped at 7 days to guarantee termination.
    nonisolated static func lastWorkdayBefore(
        _ from: Date,
        weekdays: Set<Int>,
        calendar: Calendar = .current
    ) -> Date {
        var day = calendar.startOfDay(for: from)
        for _ in 0..<7 {
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
            let weekday = calendar.component(.weekday, from: day)
            if weekdays.contains(weekday) {
                return day
            }
        }
        return day
    }
}
