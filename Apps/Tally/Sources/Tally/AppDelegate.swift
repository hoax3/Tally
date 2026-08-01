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
    private var morningBrief: MorningBriefRunner?
    private var wakeObserver: NSObjectProtocol?
    private var harvestReviewWindow: HarvestExportReviewWindow?
    private var manualEntryWindow: ManualEntryWindow?
    private var csvExportWindow: CSVExportWindow?
    private var harvestExport: HarvestExportCoordinator?
    private var contextSnapshotRepository: ContextSnapshotRepository?
    private var contextMaintenance: ContextMaintenance?
    private var persistingSink: PersistingContextSink?
    private let historyRefresh = HistoryRefreshTrigger()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        settingsStore = SettingsStore()

        menubar = MenubarController()
        menubar?.applyAppearance(
            show: settingsStore.settings.showMenubarIcon,
            style: settingsStore.settings.menubarIconStyle
        )
        menubar?.onOpenMain = { [weak self] in self?.openMain() }
        menubar?.onOpenSettings = { [weak self] in self?.openSettings() }
        menubar?.onLogManually = { [weak self] in self?.openManualEntry() }
        #if DEBUG
        menubar?.onTriggerSampleCheckIn = { [weak self] in self?.triggerSampleCheckIn() }
        menubar?.onTriggerRealCheckIn = { [weak self] in self?.triggerRealCheckIn() }
        #endif
        menubar?.onExportToHarvest = { [weak self] in self?.exportToHarvest() }
        menubar?.onExportToCSV = { [weak self] in self?.openCSVExport() }
        menubar?.onTriggerMorningBrief = { [weak self] in self?.triggerMorningBriefManually() }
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
            self.contextSnapshotRepository = ContextSnapshotRepository(database: db)
        } catch {
            print("Tally: failed to bootstrap store: \(error)")
        }
    }

    // MARK: - Pipeline

    private func startCheckInPipeline() {
        guard let repository, let contextSnapshotRepository else { return }

        let buffer = ContextRingBuffer()
        self.ringBuffer = buffer

        let sink = PersistingContextSink(buffer: buffer, repository: contextSnapshotRepository)
        self.persistingSink = sink

        let calendar = CalendarObserver()
        self.calendarObserver = calendar
        let appObserver = ActiveAppObserver(
            sink: sink,
            calendarLookup: { [weak calendar] in
                guard let calendar else { return nil }
                let now = Date()
                return calendar.events(in: now..<now.addingTimeInterval(60)).first?.id
            }
        )
        self.activeAppObserver = appObserver
        Task { await appObserver.start() }

        let maintenance = ContextMaintenance(repository: contextSnapshotRepository)
        self.contextMaintenance = maintenance
        maintenance.start()

        print("[Tally] AppDelegate: resolving providers for selected = \(settingsStore.settings.provider)")
        let providers = ProviderResolver(keychain: KeychainStore()).resolve(settingsStore.settings)
        print("[Tally] AppDelegate: provider chain = \(providers.map { $0.providerID })")
        let engine = SuggestionEngine(providers: providers)

        let harvest = HarvestExportCoordinator(
            settingsStore: settingsStore,
            repository: repository,
            keychain: KeychainStore(),
            ringBuffer: buffer
        )
        harvest.onSyncIssueCountChange = { [weak self] count in
            self?.menubar?.setSyncIssueCount(count)
        }
        self.harvestExport = harvest

        let orch = CheckInOrchestrator(
            ringBuffer: buffer,
            calendarObserver: calendar,
            suggestionEngine: engine,
            presenter: notchPresenter,
            repository: repository,
            settingsStore: settingsStore,
            contextRepository: contextSnapshotRepository,
            harvestExport: harvest
        )
        self.orchestrator = orch

        startScheduler(orch: orch)

        // 6. Catch-up controller. Detect missed hours on launch and after
        // wake-from-sleep so the user can fill them in.
        let catchup = CatchupController(
            orchestrator: orch,
            repository: repository,
            settingsStore: settingsStore,
            presenter: notchPresenter
        )
        catchup.onOpenSettings = { [weak self] in self?.openSettings(selecting: .ai) }
        catchup.onMissedHourCountChange = { [weak self] count in
            self?.menubar?.setMissedHourCount(count)
        }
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

        // 8. Morning brief runner — fires once per workday at the configured
        // brief time and presents a recap of the previous workday.
        let brief = MorningBriefRunner(
            settingsStore: settingsStore,
            repository: repository,
            presenter: notchPresenter,
            calendarObserver: calendar,
            suggestionEngine: engine
        )
        brief.onOpenHistory = { [weak self] in self?.openMain() }
        self.morningBrief = brief
        brief.start()
    }

    // MARK: - Live settings propagation

    private func handleSettingsChange(old: AppSettings, new: AppSettings) {
        if old.showMenubarIcon != new.showMenubarIcon || old.menubarIconStyle != new.menubarIconStyle {
            menubar?.applyAppearance(show: new.showMenubarIcon, style: new.menubarIconStyle)
        }
        if old.launchAtLogin != new.launchAtLogin {
            LoginItemService.setEnabled(new.launchAtLogin)
        }
        let scheduleChanged = old.workdayWeekdays != new.workdayWeekdays
            || old.workdayStart != new.workdayStart
            || old.workdayEnd != new.workdayEnd
            || old.lunchStart != new.lunchStart
            || old.lunchEnd != new.lunchEnd
            || old.checkInCadence != new.checkInCadence
            || old.customIntervalMinutes != new.customIntervalMinutes
            || old.quietWindows != new.quietWindows
        if scheduleChanged {
            print("[Tally] AppDelegate: schedule settings changed — rebuilding Scheduler")
            orchestrator?.invalidatePrefetchCache()
            rebuildScheduler()
        }
        let briefChanged = old.morningBriefEnabled != new.morningBriefEnabled
            || old.morningBriefAt != new.morningBriefAt
            || old.workdayWeekdays != new.workdayWeekdays
        if briefChanged {
            print("[Tally] AppDelegate: morning brief settings changed — restarting runner")
            morningBrief?.stop()
            morningBrief?.start()
        }
        let providerChanged = old.provider != new.provider
            || old.ollamaModel != new.ollamaModel
            || old.ollamaEndpoint != new.ollamaEndpoint
            || old.lmStudioModel != new.lmStudioModel
            || old.lmStudioEndpoint != new.lmStudioEndpoint
        if providerChanged {
            print("[Tally] AppDelegate: provider config changed — rebuilding engine")
            orchestrator?.invalidatePrefetchCache()
            rebuildSuggestionEngine()
        }
    }

    private func startScheduler(orch: CheckInOrchestrator) {
        let window = WorkdayConfig.window(from: settingsStore.settings)
        let cadence = WorkdayConfig.cadence(from: settingsStore.settings)
        let scheduler = Scheduler(
            window: window,
            cadence: cadence,
            onPrefetch: { [weak orch] instant in
                guard let orch else { return }
                await orch.prefetchCheckIn(at: instant)
            },
            onFire: { [weak orch] instant in
                guard let orch else { return }
                await orch.performCheckIn(at: instant)
            }
        )
        self.scheduler = scheduler
        scheduler.start()
    }

    private func rebuildScheduler() {
        guard let orch = orchestrator else { return }
        scheduler?.stop()
        startScheduler(orch: orch)
    }

    private func rebuildSuggestionEngine() {
        guard let orch = orchestrator else { return }
        let providers = ProviderResolver(keychain: KeychainStore()).resolve(settingsStore.settings)
        print("[Tally] AppDelegate: new provider chain = \(providers.map { $0.providerID })")
        orch.suggestionEngine = SuggestionEngine(providers: providers)
    }

    // MARK: - Windows

    private func openMain() {
        if mainWindow == nil {
            mainWindow = MainWindow(repository: repository, historyRefresh: historyRefresh)
        }
        mainWindow?.show()
    }

    private func openCSVExport() {
        guard let repository else {
            presentExportResult(title: "Export failed", message: "Store not ready.")
            return
        }
        let window = CSVExportWindow(repository: repository)
        self.csvExportWindow = window
        window.show()
    }

    private func openManualEntry() {
        guard let repository else {
            print("[Tally] AppDelegate: openManualEntry called before repository ready")
            return
        }
        // Always present a fresh window so the form is blank for each invocation.
        let window = ManualEntryWindow(repository: repository) { [weak self] in
            self?.historyRefresh.bump()
        }
        self.manualEntryWindow = window
        window.show()
    }

    private func openSettings(selecting tab: SettingsWindow.Tab? = nil) {
        if settingsWindow == nil {
            settingsWindow = SettingsWindow(settings: settingsStore)
        }
        settingsWindow?.show(selecting: tab)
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
                message: "Open Settings → Integrations and add your Personal Access Token + Account ID."
            )
            return
        }
        let client = HarvestClient(
            token: pat,
            accountID: settings.harvestAccountID,
            contactEmail: settings.harvestContactEmail
        )
        Task {
            // 1. Load today's confirmed + unexported entries.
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
            let confirmedAll = entries.filter { $0.status == .confirmed }
            let alreadyExported = confirmedAll.filter { $0.harvestEntryID != nil }
            let toPush = confirmedAll.filter { $0.harvestEntryID == nil }
            guard !toPush.isEmpty else {
                let msg = alreadyExported.isEmpty
                    ? "No confirmed entries today."
                    : "All \(alreadyExported.count) confirmed entr\(alreadyExported.count == 1 ? "y was" : "ies were") already exported."
                self.presentExportResult(title: "Nothing to export", message: msg)
                return
            }

            // 2. Fetch projects for the picker dropdowns.
            let projects: [HarvestProject]
            do {
                projects = try await client.listProjects()
            } catch {
                self.presentExportResult(
                    title: "Couldn't load Harvest projects",
                    message: "\(error). Check your PAT, Account ID, and network."
                )
                return
            }
            guard !projects.isEmpty else {
                self.presentExportResult(
                    title: "No assigned projects",
                    message: "Your Harvest account has no project assignments. Ask your admin to assign you to a project."
                )
                return
            }

            // 3. Open the review window for the user to confirm per-entry pickers.
            self.openHarvestReview(
                entries: toPush,
                projects: projects,
                defaultProjectID: settings.harvestDefaultProjectID,
                defaultTaskID: settings.harvestDefaultTaskID,
                alreadyExported: alreadyExported.count,
                client: client,
                repository: repository
            )
        }
    }

    private func openHarvestReview(
        entries: [TimeEntry],
        projects: [HarvestProject],
        defaultProjectID: String,
        defaultTaskID: String,
        alreadyExported: Int,
        client: HarvestClient,
        repository: TimeEntryRepository
    ) {
        let window = HarvestExportReviewWindow(
            entries: entries,
            projects: projects,
            defaultProjectID: defaultProjectID,
            defaultTaskID: defaultTaskID,
            onExport: { [weak self] plans in
                self?.harvestReviewWindow?.close()
                self?.harvestReviewWindow = nil
                Task { [weak self] in
                    await self?.pushHarvestPlans(plans, alreadyExported: alreadyExported, client: client, repository: repository)
                }
            },
            onCancel: { [weak self] in
                self?.harvestReviewWindow?.close()
                self?.harvestReviewWindow = nil
            }
        )
        self.harvestReviewWindow = window
        window.show()
    }

    private func pushHarvestPlans(
        _ plans: [HarvestClient.PushPlan],
        alreadyExported: Int,
        client: HarvestClient,
        repository: TimeEntryRepository
    ) async {
        print("[Tally] Harvest export: pushing \(plans.count) plan(s); skipping \(alreadyExported) already exported")
        let results = await client.pushBatch(plans)
        let plansByID = Dictionary(uniqueKeysWithValues: plans.map { ($0.entry.id, $0) })
        var successes = 0
        var failures = 0
        for r in results {
            switch r.outcome {
            case .success(let harvestID):
                successes += 1
                guard let plan = plansByID[r.entryID] else {
                    print("[Tally] Harvest export: success but no plan for \(r.entryID)")
                    continue
                }
                do {
                    try await repository.markExported(
                        id: r.entryID,
                        harvestEntryID: harvestID,
                        projectID: plan.projectID,
                        taskID: plan.taskID,
                        projectName: plan.projectName,
                        taskName: plan.taskName,
                        at: Date()
                    )
                } catch {
                    print("[Tally] Harvest export: failed to persist Harvest id for \(r.entryID) — \(error)")
                }
            case .failure(let err):
                failures += 1
                print("[Tally] Harvest export: entry \(r.entryID) failed — \(err)")
            }
        }
        let skippedNote = alreadyExported == 0
            ? ""
            : " Skipped \(alreadyExported) already exported."
        self.presentExportResult(
            title: failures == 0 ? "Exported to Harvest" : "Export partially failed",
            message: "\(successes) succeeded, \(failures) failed.\(skippedNote) See Console for details."
        )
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

    private func triggerMorningBriefManually() {
        guard let runner = morningBrief else { return }
        Task { await runner.triggerManually() }
    }

    #if DEBUG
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
        let state = CheckInPanelState(status: .ready(suggestions: sample))
        notchPresenter.show(
            hourLabel: "4:00 – 5:00 PM",
            state: state,
            onConfirm: { _ in },
            onSkip: {},
            onDraft: { _ in },
            onEscape: {}
        )
    }
    #endif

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
