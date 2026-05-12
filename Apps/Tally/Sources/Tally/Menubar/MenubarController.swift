import AppKit

@MainActor
final class MenubarController: NSObject {
    private let statusItem: NSStatusItem

    var onOpenMain: (() -> Void)?
    var onOpenSettings: (() -> Void)?
    var onTriggerSampleCheckIn: (() -> Void)?
    var onRunSetupWizard: (() -> Void)?

    override init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        configure()
    }

    private func configure() {
        if let button = statusItem.button {
            let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
            button.image = NSImage(systemSymbolName: "clock.badge", accessibilityDescription: "Tally")?
                .withSymbolConfiguration(config)
            button.toolTip = "Tally"
        }
        statusItem.menu = makeMenu()
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()

        let openItem = NSMenuItem(title: "Open Tally", action: #selector(openMain), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(NSMenuItem.separator())

        let sampleItem = NSMenuItem(title: "Trigger Sample Check-In", action: #selector(triggerSample), keyEquivalent: "")
        sampleItem.target = self
        menu.addItem(sampleItem)

        let wizardItem = NSMenuItem(title: "Run Setup Wizard…", action: #selector(runWizard), keyEquivalent: "")
        wizardItem.target = self
        menu.addItem(wizardItem)

        menu.addItem(NSMenuItem.separator())

        menu.addItem(
            NSMenuItem(title: "Quit Tally", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        )
        return menu
    }

    @objc private func openMain() { onOpenMain?() }
    @objc private func openSettings() { onOpenSettings?() }
    @objc private func triggerSample() { onTriggerSampleCheckIn?() }
    @objc private func runWizard() { onRunSetupWizard?() }
}
