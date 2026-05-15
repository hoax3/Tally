import AppKit
import SwiftUI

@MainActor
final class SettingsWindow: NSWindowController {
    convenience init(settings: SettingsStore) {
        let hosting = NSHostingController(rootView: SettingsRootView(settings: settings))
        let window = NSWindow(contentViewController: hosting)
        window.title = "Tally Settings"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 560, height: 460))
        window.center()
        self.init(window: window)
    }

    func show() {
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

struct SettingsRootView: View {
    @Bindable var settings: SettingsStore

    var body: some View {
        TabView {
            GeneralTab(settings: settings)
                .tabItem { Label("General", systemImage: "gear") }
            ScheduleTab(settings: settings)
                .tabItem { Label("Schedule", systemImage: "calendar") }
            AITab(settings: settings)
                .tabItem { Label("AI", systemImage: "sparkles") }
            IntegrationsTab(settings: settings)
                .tabItem { Label("Integrations", systemImage: "arrow.triangle.2.circlepath") }
        }
        .padding(20)
        .frame(minWidth: 540, minHeight: 420)
        .background(Palette.background)
        .preferredColorScheme(.dark)
    }
}
