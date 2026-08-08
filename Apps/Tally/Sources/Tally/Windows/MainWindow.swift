import AppKit
import SwiftUI
import TallyStore

@MainActor
final class MainWindow: NSWindowController {
    private var navigation: MainNavigationHolder?

    convenience init(
        repository: TimeEntryRepository?,
        historyRefresh: HistoryRefreshTrigger,
        settings: SettingsStore,
        navigation: MainNavigationHolder
    ) {
        let hosting = NSHostingController(
            rootView: MainSplitView(
                repository: repository,
                historyRefresh: historyRefresh,
                settings: settings,
                navigation: navigation
            )
        )
        let window = NSWindow(contentViewController: hosting)
        window.title = "Tally"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 880, height: 600))
        window.center()
        window.setFrameAutosaveName("TallyMainWindow")
        self.init(window: window)
        self.navigation = navigation
    }

    func show(selecting pane: MainPane? = nil, settingsTab: SettingsTab? = nil) {
        if let pane {
            navigation?.pane = pane
        }
        if let settingsTab {
            navigation?.settingsTab = settingsTab.rawValue
        }
        NSApp.setActivationPolicy(.regular)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
