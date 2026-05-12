import AppKit
import SwiftUI
import TallyKit
import TallyStore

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

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        settingsStore = SettingsStore()

        menubar = MenubarController()
        menubar?.onOpenMain = { [weak self] in self?.openMain() }
        menubar?.onOpenSettings = { [weak self] in self?.openSettings() }
        menubar?.onTriggerSampleCheckIn = { [weak self] in self?.triggerSampleCheckIn() }

        Task { [weak self] in
            await self?.bootstrapStore()
        }

        if !settingsStore.settings.hasCompletedFirstRun {
            presentWizard()
        }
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

    private func openSettings() {
        if settingsWindow == nil {
            settingsWindow = SettingsWindow(settings: settingsStore)
        }
        settingsWindow?.show()
    }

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

    private func openMain() {
        if mainWindow == nil {
            mainWindow = MainWindow(repository: repository)
        }
        mainWindow?.show()
    }
}
