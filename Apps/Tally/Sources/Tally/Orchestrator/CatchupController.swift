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
    private let presenter: NotchPresenter

    private var queue: [Date] = []
    private var presenting = false
    /// True while the summary card is on screen. Suppresses duplicate
    /// summary prompts triggered by wake-from-sleep.
    private var summaryShowing = false

    /// Called when the user picks "Set up AI first →" on the summary card.
    var onOpenSettings: (() -> Void)?

    /// Fired with the number of missed hours detected (0 when none).
    var onMissedHourCountChange: ((Int) -> Void)?

    init(
        orchestrator: CheckInOrchestrator,
        repository: TimeEntryRepository,
        settingsStore: SettingsStore,
        presenter: NotchPresenter
    ) {
        self.orchestrator = orchestrator
        self.repository = repository
        self.settingsStore = settingsStore
        self.presenter = presenter
    }

    /// Find missed hours. If multiple, prompt the user with a summary card
    /// to choose walk-through / auto-draft / later. If a single hour is
    /// missed, present it directly (no summary friction).
    func detectAndPresent(now: Date = Date()) async {
        guard !summaryShowing else { return }
        let settings = settingsStore.settings
        let workday = WorkdayConfig.window(from: settings)
        let cadence = WorkdayConfig.cadence(from: settings)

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
        let queued = Set(queue)
        let toAdd = missed.filter { !queued.contains($0) }
        if toAdd.isEmpty {
            print("[Tally] CatchupController: no missed hours")
            onMissedHourCountChange?(0)
            return
        }
        onMissedHourCountChange?(toAdd.count)
        print("[Tally] CatchupController: detected \(toAdd.count) missed hour(s)")

        // Single missed hour: skip the summary and go straight to walk-through.
        if toAdd.count == 1 {
            queue.append(contentsOf: toAdd)
            await presentNextIfIdle()
            return
        }

        // Multiple: present the summary card so the user picks how to handle.
        summaryShowing = true
        let labels = toAdd.prefix(6).map(Self.hourLabel(_:))
        let aiEnabled = settings.provider != .none
        presenter.showCatchupSummary(
            missedCount: toAdd.count,
            hourLabels: labels,
            aiEnabled: aiEnabled,
            onWalkThrough: { [weak self] in
                guard let self else { return }
                self.queue.append(contentsOf: toAdd)
                Task { @MainActor [weak self] in await self?.presentNextIfIdle() }
            },
            onAutoDraft: { [weak self] in
                guard let self else { return }
                Task { @MainActor [weak self] in await self?.autoDraftAll(toAdd) }
            },
            onSetupAI: { [weak self] in
                self?.onOpenSettings?()
            },
            onLater: { /* nothing — user dismissed; we'll re-prompt next launch */ },
            onClose: { [weak self] in
                self?.summaryShowing = false
            }
        )
    }

    private func presentNextIfIdle() async {
        guard !presenting else { return }
        guard let next = queue.first else {
            onMissedHourCountChange?(0)
            return
        }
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

    private func autoDraftAll(_ hours: [Date]) async {
        print("[Tally] CatchupController: auto-drafting \(hours.count) hour(s)")
        for hour in hours {
            await orchestrator.draftAndPersist(at: hour)
        }
        print("[Tally] CatchupController: auto-draft complete")
    }

    private static func hourLabel(_ hour: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "ha"
        f.amSymbol = "a"
        f.pmSymbol = "p"
        return f.string(from: hour).lowercased()
    }

}
