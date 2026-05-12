import AppKit
import SwiftUI
import TallyKit
import TallyStore
import ContextObservers
import SuggestionEngine
import Scheduler

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var menubar: MenubarController?
    private var mainWindow: MainWindow?
    private var settingsWindow: SettingsWindow?
    private var wizardWindow: NSWindow?
    private var settingsStore: SettingsStore!
    private var database: Database?
    private var repository: TimeEntryRepository?
    private let notchPresenter = NotchPresenter()

    private var ringBuffer: ContextRingBuffer?
    private var activeAppObserver: ActiveAppObserver?
    private var calendarObserver: CalendarObserver?
    private var orchestrator: CheckInOrchestrator?
    private var scheduler: Scheduler?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        settingsStore = SettingsStore()

        menubar = MenubarController()
        menubar?.onOpenMain = { [weak self] in self?.openMain() }
        menubar?.onOpenSettings = { [weak self] in self?.openSettings() }
        menubar?.onTriggerSampleCheckIn = { [weak self] in self?.triggerSampleCheckIn() }
        menubar?.onRunSetupWizard = { [weak self] in self?.presentWizard() }

        Task { [weak self] in
            await self?.bootstrapStore()
            await MainActor.run { self?.startCheckInPipeline() }
        }

        if !settingsStore.settings.hasCompletedFirstRun {
            presentWizard()
        }
    }

    // MARK: - Store bootstrap

    private func bootstrapStore() async {
        do {
            let supportDir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            let dir = supportDir.appendingPathComponent("Tally", isDirectory: true)
            let url = dir.appendingPathComponent("tally.sqlite")
            let db = try Database.at(url: url)
            try await Migrations.migrate(db)
            self.database = db
            self.repository = TimeEntryRepository(database: db)
        } catch {
            print("Tally: failed to bootstrap store: \(error)")
        }
    }

    // MARK: - Pipeline

    private func startCheckInPipeline() {
        guard let repository else { return }

        // 1. Shared context ring buffer.
        let buffer = ContextRingBuffer()
        self.ringBuffer = buffer

        // 2. Observers.
        let calendar = CalendarObserver()
        self.calendarObserver = calendar
        let appObserver = ActiveAppObserver(sink: buffer)
        self.activeAppObserver = appObserver

        Task { await appObserver.start() }

        // 3. Suggestion engine via ProviderResolver.
        let providers = ProviderResolver(keychain: KeychainStore()).resolve(settingsStore.settings)
        let engine = SuggestionEngine(providers: providers)

        // 4. Orchestrator.
        let orch = CheckInOrchestrator(
            ringBuffer: buffer,
            calendarObserver: calendar,
            suggestionEngine: engine,
            presenter: notchPresenter,
            repository: repository,
            settingsStore: settingsStore
        )
        self.orchestrator = orch

        // 5. Scheduler from current settings.
        let window = makeWorkdayWindow(from: settingsStore.settings)
        let cadence = makeCadence(from: settingsStore.settings.checkInCadence)
        let scheduler = Scheduler(
            window: window,
            cadence: cadence,
            onFire: { [weak orch] instant in
                guard let orch else { return }
                await orch.performCheckIn(at: instant)
            }
        )
        self.scheduler = scheduler
        scheduler.start()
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

    // MARK: - Windows

    private func openMain() {
        if mainWindow == nil {
            mainWindow = MainWindow(repository: repository)
        }
        mainWindow?.show()
    }

    private func openSettings() {
        if settingsWindow == nil {
            settingsWindow = SettingsWindow(settings: settingsStore)
        }
        settingsWindow?.show()
    }

    private func triggerSampleCheckIn() {
        let sample = [
            Suggestion(text: "PR review · acme/web", rank: 1, providerID: "sample", rationale: nil),
            Suggestion(text: "Slack — design sync w/ Maya", rank: 2, providerID: "sample", rationale: nil),
            Suggestion(text: "Planning — Q2 roadmap doc", rank: 3, providerID: "sample", rationale: nil),
        ]
        notchPresenter.show(
            hourLabel: "4:00 – 5:00 PM",
            suggestions: sample,
            onConfirm: { _ in },
            onEdit: {},
            onSkip: {}
        )
    }

    private func presentWizard() {
        let hosting = NSHostingController(
            rootView: FirstRunWizard(settings: settingsStore) { [weak self] in
                self?.wizardWindow?.orderOut(nil)
                self?.wizardWindow = nil
            }
        )
        let win = NSWindow(contentViewController: hosting)
        win.styleMask = [.titled, .closable]
        win.title = "Set up Tally"
        win.isReleasedWhenClosed = false
        win.setContentSize(NSSize(width: 520, height: 420))
        win.center()
        wizardWindow = win
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
    }
}
