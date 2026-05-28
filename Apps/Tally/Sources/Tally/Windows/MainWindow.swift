import AppKit
import SwiftUI
import TallyStore

@MainActor
final class MainWindow: NSWindowController {
    convenience init(repository: TimeEntryRepository?, historyRefresh: HistoryRefreshTrigger) {
        let hosting = NSHostingController(
            rootView: MainSplitView(repository: repository, historyRefresh: historyRefresh)
        )
        let window = NSWindow(contentViewController: hosting)
        window.title = "Tally"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 720, height: 480))
        window.center()
        self.init(window: window)
    }

    func show() {
        NSApp.setActivationPolicy(.regular)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
