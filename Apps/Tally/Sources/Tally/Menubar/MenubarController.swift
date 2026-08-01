import AppKit

@MainActor
final class MenubarController: NSObject {
    private let statusItem: NSStatusItem

    var onOpenMain: (() -> Void)?
    var onOpenSettings: (() -> Void)?
    var onLogManually: (() -> Void)?
    var onTriggerSampleCheckIn: (() -> Void)?
    var onTriggerRealCheckIn: (() -> Void)?
    var onExportToHarvest: (() -> Void)?
    var onExportToCSV: (() -> Void)?
    var onTriggerMorningBrief: (() -> Void)?
    var onRunSetupWizard: (() -> Void)?

    override init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        statusItem.menu = makeMenu()
        applyAppearance(show: true, style: .tally)
    }

    private var missedHourCount = 0
    private var syncIssueCount = 0
    private var iconStyle: AppSettings.MenubarIconStyle = .tally

    func applyAppearance(show: Bool, style: AppSettings.MenubarIconStyle) {
        iconStyle = style
        statusItem.isVisible = show
        guard show else { return }
        refreshButtonTitle()
    }

    func setMissedHourCount(_ count: Int) {
        missedHourCount = max(0, count)
        refreshButtonTitle()
    }

    func setSyncIssueCount(_ count: Int) {
        syncIssueCount = max(0, count)
        refreshButtonTitle()
    }

    private func refreshButtonTitle() {
        guard let button = statusItem.button else { return }
        button.toolTip = "Tally"
        let badge = badgeSuffix()
        switch iconStyle {
        case .tally:
            if let image = Self.tallyMenuImage() {
                button.image = image
                button.imagePosition = badge.isEmpty ? .imageOnly : .imageLeading
                button.title = badge.isEmpty ? "" : badge.trimmingCharacters(in: .whitespaces)
                button.font = NSFont.systemFont(ofSize: 12, weight: .semibold)
                statusItem.length = badge.isEmpty ? NSStatusItem.squareLength : NSStatusItem.variableLength
            } else {
                // Bundle asset missing (e.g. bare `swift run`) — fall back to a letter.
                button.image = nil
                button.title = "T" + badge
                button.font = NSFont.systemFont(ofSize: 13, weight: .bold)
                statusItem.length = NSStatusItem.variableLength
            }
        case .clock:
            statusItem.length = NSStatusItem.variableLength
            if badge.isEmpty {
                button.title = ""
                let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
                let image = NSImage(systemSymbolName: "clock", accessibilityDescription: "Tally")?
                    .withSymbolConfiguration(config)
                image?.isTemplate = true
                button.image = image
            } else {
                button.image = nil
                button.title = "⏱" + badge
                button.font = NSFont.systemFont(ofSize: 12, weight: .semibold)
            }
        case .dot:
            statusItem.length = NSStatusItem.variableLength
            button.image = nil
            button.title = "●" + badge
            button.font = NSFont.systemFont(ofSize: 10, weight: .bold)
        }
    }

    /// Flaticon tally-marks silhouette — white glyph (not a template).
    private static func tallyMenuImage() -> NSImage? {
        let pointSize = NSSize(width: 18, height: 18)
        let image: NSImage?
        if let named = NSImage(named: "MenuBarIcon") {
            image = named.copy() as? NSImage
        } else if let url = Bundle.main.url(forResource: "MenuBarIcon", withExtension: "png") {
            image = NSImage(contentsOf: url)
        } else {
            image = nil
        }
        guard let image else { return nil }
        image.size = pointSize
        image.isTemplate = false
        return image
    }

    private func badgeSuffix() -> String {
        var parts: [String] = []
        if missedHourCount > 0 { parts.append("\(missedHourCount)") }
        if syncIssueCount > 0 { parts.append("⚠\(syncIssueCount)") }
        guard !parts.isEmpty else { return "" }
        return " " + parts.joined(separator: " ")
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()

        let openItem = NSMenuItem(title: "Open Tally", action: #selector(openMain), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let logItem = NSMenuItem(title: "Log Hour Manually…", action: #selector(logManually), keyEquivalent: "l")
        logItem.target = self
        menu.addItem(logItem)

        menu.addItem(NSMenuItem.separator())

        #if DEBUG
        let sampleItem = NSMenuItem(title: "Trigger Sample Check-In", action: #selector(triggerSample), keyEquivalent: "")
        sampleItem.target = self
        menu.addItem(sampleItem)

        let realItem = NSMenuItem(title: "Trigger Real Check-In Now", action: #selector(triggerReal), keyEquivalent: "")
        realItem.target = self
        menu.addItem(realItem)
        #endif

        let briefItem = NSMenuItem(title: "Show Morning Brief…", action: #selector(triggerBrief), keyEquivalent: "")
        briefItem.target = self
        menu.addItem(briefItem)

        menu.addItem(NSMenuItem.separator())

        let exportItem = NSMenuItem(title: "Export Today to Harvest", action: #selector(exportHarvest), keyEquivalent: "")
        exportItem.target = self
        menu.addItem(exportItem)

        let csvItem = NSMenuItem(title: "Export to CSV…", action: #selector(exportCSV), keyEquivalent: "")
        csvItem.target = self
        menu.addItem(csvItem)

        menu.addItem(NSMenuItem.separator())

        let wizardItem = NSMenuItem(title: "Run Setup Wizard…", action: #selector(runWizard), keyEquivalent: "")
        wizardItem.target = self
        menu.addItem(wizardItem)

        let releasesItem = NSMenuItem(title: "View releases…", action: #selector(viewReleases), keyEquivalent: "")
        releasesItem.target = self
        menu.addItem(releasesItem)

        menu.addItem(NSMenuItem.separator())

        menu.addItem(
            NSMenuItem(title: "Quit Tally", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        )
        return menu
    }

    @objc private func openMain() { onOpenMain?() }
    @objc private func openSettings() { onOpenSettings?() }
    @objc private func logManually() { onLogManually?() }
    @objc private func triggerSample() { onTriggerSampleCheckIn?() }
    @objc private func triggerReal() { onTriggerRealCheckIn?() }
    @objc private func exportHarvest() { onExportToHarvest?() }
    @objc private func exportCSV() { onExportToCSV?() }
    @objc private func triggerBrief() { onTriggerMorningBrief?() }
    @objc private func runWizard() { onRunSetupWizard?() }
    @objc private func viewReleases() { UpdaterController.checkForUpdates() }
}
