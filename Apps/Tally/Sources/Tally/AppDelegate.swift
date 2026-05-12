import AppKit
import TallyKit
import TallyStore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var menubar: MenubarController?
    private var mainWindow: MainWindow?
    private var settingsWindow: SettingsWindow?
    private var settingsStore: SettingsStore!
    private var database: Database?
    private var repository: TimeEntryRepository?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        settingsStore = SettingsStore()

        menubar = MenubarController()
        menubar?.onOpenMain = { [weak self] in self?.openMain() }
        menubar?.onOpenSettings = { [weak self] in self?.openSettings() }
        menubar?.onTriggerSampleCheckIn = { /* wired in Task 22 */ }

        Task { [weak self] in
            await self?.bootstrapStore()
        }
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
