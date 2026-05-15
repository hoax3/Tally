import Foundation
import TallyKit
import TallyStore
import Scheduler

/// Detects workday hours that have passed without a recorded entry, then
/// walks the user through them one notch panel at a time. Triggered on app
/// launch and after wake-from-sleep.
@MainActor
final class CatchupController {
    private let orchestrator: CheckInOrchestrator
    private let repository: TimeEntryRepository
    private let settingsStore: SettingsStore

    private var queue: [Date] = []
    private var presenting = false

    init(
        orchestrator: CheckInOrchestrator,
        repository: TimeEntryRepository,
        settingsStore: SettingsStore
    ) {
        self.orchestrator = orchestrator
        self.repository = repository
        self.settingsStore = settingsStore
    }

    /// Find missed hours and present them one at a time. Safe to call multiple
    /// times — already-queued hours aren't enqueued twice.
    func detectAndPresent(now: Date = Date()) async {
        let settings = settingsStore.settings
        let workday = makeWorkdayWindow(from: settings)
        let cadence = makeCadence(from: settings.checkInCadence)

        let lookbackDays = 1  // today only, to avoid Monday-morning ambush
        let calendar = Calendar.current
        let lookbackStart = calendar.startOfDay(
            for: now.addingTimeInterval(-Double(lookbackDays - 1) * 86_400)
        )
        let existing = (try? await repository.fetch(in: lookbackStart..<now)) ?? []

        let missed = CatchupDetector.missedHours(
            now: now,
            workday: workday,
            cadence: cadence,
            existingEntries: existing,
            lookbackDays: lookbackDays
        )
        // Deduplicate against anything we already have queued or are presenting.
        let queued = Set(queue)
        let toAdd = missed.filter { !queued.contains($0) }
        if toAdd.isEmpty {
            print("[Tally] CatchupController: no missed hours")
            return
        }
        print("[Tally] CatchupController: queueing \(toAdd.count) missed hour(s)")
        queue.append(contentsOf: toAdd)
        await presentNextIfIdle()
    }

    private func presentNextIfIdle() async {
        guard !presenting else { return }
        guard let next = queue.first else { return }
        queue.removeFirst()
        presenting = true
        await orchestrator.performCheckIn(at: next) { [weak self] in
            Task { [weak self] in
                guard let self else { return }
                self.presenting = false
                await self.presentNextIfIdle()
            }
        }
    }

    private func makeWorkdayWindow(from settings: AppSettings) -> WorkdayWindow {
        let start = WorkdayWindow.TimeOfDay(
            hour: settings.workdayStart.hour,
            minute: settings.workdayStart.minute
        )
        let end = WorkdayWindow.TimeOfDay(
            hour: settings.workdayEnd.hour,
            minute: settings.workdayEnd.minute
        )
        let lunch: WorkdayWindow.Range? = {
            guard let ls = settings.lunchStart, let le = settings.lunchEnd else { return nil }
            return WorkdayWindow.Range(
                start: .init(hour: ls.hour, minute: ls.minute),
                end: .init(hour: le.hour, minute: le.minute)
            )
        }()
        return WorkdayWindow(
            weekdays: settings.workdayWeekdays,
            dayRange: .init(start: start, end: end),
            lunch: lunch
        )
    }

    private func makeCadence(from setting: AppSettings.CheckInCadence) -> CheckInCadence {
        switch setting {
        case .everyHour: return .everyHour
        case .every30Min: return .everyHalfHour
        case .custom: return .everyHour
        }
    }
}
