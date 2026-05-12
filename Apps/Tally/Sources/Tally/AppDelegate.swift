import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var menubar: MenubarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        menubar = MenubarController()
        menubar?.onOpenMain = { /* wired in Task 7 */ }
        menubar?.onOpenSettings = { /* wired in Task 10 */ }
        menubar?.onTriggerSampleCheckIn = { /* wired in Task 22 */ }
    }
}
