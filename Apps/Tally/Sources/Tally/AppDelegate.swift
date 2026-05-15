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
    private var catchup: CatchupController?
    private var wakeObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        settingsStore = SettingsStore()

        menubar = MenubarController()
        menubar?.onOpenMain = { [weak self] in self?.openMain() }
        menubar?.onOpenSettings = { [weak self] in self?.openSettings() }
        menubar?.onTriggerSampleCheckIn = { [weak self] in self?.triggerSampleCheckIn() }
        menubar?.onTriggerRealCheckIn = { [weak self] in self?.triggerRealCheckIn() }
        menubar?.onExportToHarvest = { [weak self] in self?.exportToHarvest() }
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
        print("[Tally] AppDelegate: resolving providers for selected = \(settingsStore.settings.provider)")
        let providers = ProviderResolver(keychain: KeychainStore()).resolve(settingsStore.settings)
        print("[Tally] AppDelegate: provider chain = \(providers.map { $0.providerID })")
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

        // 6. Catch-up controller. Detect missed hours on launch and after
        // wake-from-sleep so the user can fill them in.
        let catchup = CatchupController(
            orchestrator: orch,
            repository: repository,
            settingsStore: settingsStore
        )
        self.catchup = catchup
        Task { await catchup.detectAndPresent() }

        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.catchup?.detectAndPresent()
            }
        }

        // 7. Live-propagate settings changes that affect the running pipeline.
        settingsStore.onChange = { [weak self] old, new in
            self?.handleSettingsChange(old: old, new: new)
        }
    }

    // MARK: - Live settings propagation

    private func handleSettingsChange(old: AppSettings, new: AppSettings) {
        let scheduleChanged = old.workdayWeekdays != new.workdayWeekdays
            || old.workdayStart != new.workdayStart
            || old.workdayEnd != new.workdayEnd
            || old.lunchStart != new.lunchStart
            || old.lunchEnd != new.lunchEnd
            || old.checkInCadence != new.checkInCadence
        if scheduleChanged {
            print("[Tally] AppDelegate: schedule settings changed — rebuilding Scheduler")
            rebuildScheduler()
        }
        let providerChanged = old.provider != new.provider
            || old.ollamaModel != new.ollamaModel
            || old.ollamaEndpoint != new.ollamaEndpoint
        if providerChanged {
            print("[Tally] AppDelegate: provider config changed — rebuilding engine")
            rebuildSuggestionEngine()
        }
    }

    private func rebuildScheduler() {
        guard let orch = orchestrator else { return }
        scheduler?.stop()
        let window = makeWorkdayWindow(from: settingsStore.settings)
        let cadence = makeCadence(from: settingsStore.settings.checkInCadence)
        let newScheduler = Scheduler(
            window: window,
            cadence: cadence,
            onFire: { [weak orch] instant in
                guard let orch else { return }
                await orch.performCheckIn(at: instant)
            }
        )
        self.scheduler = newScheduler
        newScheduler.start()
    }

    private func rebuildSuggestionEngine() {
        guard let orch = orchestrator else { return }
        let providers = ProviderResolver(keychain: KeychainStore()).resolve(settingsStore.settings)
        print("[Tally] AppDelegate: new provider chain = \(providers.map { $0.providerID })")
        orch.suggestionEngine = SuggestionEngine(providers: providers)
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

    private func exportToHarvest() {
        guard let repository else {
            presentExportResult(title: "Export failed", message: "Store not ready.")
            return
        }
        let settings = settingsStore.settings
        let pat = (try? KeychainStore().get(HarvestClient.patKeychainKey)) ?? ""
        if pat.isEmpty || settings.harvestAccountID.isEmpty {
            presentExportResult(
                title: "Harvest not configured",
                message: "Open Settings → Integrations and add your Personal Access Token, Account ID, and default project / task."
            )
            return
        }
        if settings.harvestDefaultProjectID.isEmpty || settings.harvestDefaultTaskID.isEmpty {
            presentExportResult(
                title: "Missing default project",
                message: "Open Settings → Integrations and set a default Project ID + Task ID."
            )
            return
        }
        let client = HarvestClient(
            token: pat,
            accountID: settings.harvestAccountID,
            contactEmail: settings.harvestContactEmail
        )
        Task {
            let calendar = Calendar.current
            let dayStart = calendar.startOfDay(for: Date())
            let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
            let entries: [TimeEntry]
            do {
                entries = try await repository.fetch(in: dayStart..<dayEnd)
            } catch {
                self.presentExportResult(title: "Export failed", message: "Couldn't load entries: \(error)")
                return
            }
            let confirmed = entries.filter { $0.status == .confirmed }
            guard !confirmed.isEmpty else {
                self.presentExportResult(title: "Nothing to export", message: "No confirmed entries today.")
                return
            }
            print("[Tally] Harvest export: pushing \(confirmed.count) entry(ies)")
            let results = await client.pushBatch(
                confirmed,
                defaultProjectID: settings.harvestDefaultProjectID,
                defaultTaskID: settings.harvestDefaultTaskID
            )
            let successes = results.filter {
                if case .success = $0.outcome { return true }
                return false
            }.count
            let failures = results.count - successes
            for r in results {
                if case .failure(let err) = r.outcome {
                    print("[Tally] Harvest export: entry \(r.entryID) failed — \(err)")
                }
            }
            self.presentExportResult(
                title: failures == 0 ? "Exported to Harvest" : "Export partially failed",
                message: "\(successes) succeeded, \(failures) failed. See Console for details."
            )
        }
    }

    private func presentExportResult(title: String, message: String) {
        Task { @MainActor in
            let alert = NSAlert()
            alert.messageText = title
            alert.informativeText = message
            alert.addButton(withTitle: "OK")
            alert.runModal()
        }
    }

    private func triggerRealCheckIn() {
        guard let orch = orchestrator else {
            print("Tally: orchestrator not ready — pipeline failed to start")
            return
        }
        Task { await orch.performCheckIn(at: Date()) }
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
