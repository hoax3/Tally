import AppKit
import SwiftUI

@MainActor
final class SettingsWindow: NSWindowController {
    enum Tab: String { case general, schedule, ai, integrations, about }

    /// Same instance the SwiftUI root view is bound to — flipping
    /// `selectedTab` here switches the visible tab.
    private var viewHolder: SettingsRootHolder?

    convenience init(settings: SettingsStore) {
        let holder = SettingsRootHolder()
        let root = SettingsRootView(settings: settings, holder: holder)
        let hosting = NSHostingController(rootView: root)
        let window = NSWindow(contentViewController: hosting)
        window.title = "Tally Settings"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 560, height: 460))
        window.center()
        self.init(window: window)
        self.viewHolder = holder
    }

    func show(selecting tab: Tab? = nil) {
        if let tab { viewHolder?.selectedTab = tab.rawValue }
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

/// Shared mutable holder so the SwiftUI root view and the NSWindowController
/// can both manipulate the active tab. The view binds to `selectedTab` via
/// @Bindable so changes from outside propagate into TabView.
@Observable
@MainActor
final class SettingsRootHolder {
    var selectedTab: String = SettingsWindow.Tab.general.rawValue
}

struct SettingsRootView: View {
    @Bindable var settings: SettingsStore
    @Bindable var holder: SettingsRootHolder

    var body: some View {
        TabView(selection: $holder.selectedTab) {
            GeneralTab(settings: settings)
                .tabItem { Label("General", systemImage: "gear") }
                .tag(SettingsWindow.Tab.general.rawValue)
            ScheduleTab(settings: settings)
                .tabItem { Label("Schedule", systemImage: "calendar") }
                .tag(SettingsWindow.Tab.schedule.rawValue)
            AITab(settings: settings)
                .tabItem { Label("AI", systemImage: "sparkles") }
                .tag(SettingsWindow.Tab.ai.rawValue)
            IntegrationsTab(settings: settings)
                .tabItem { Label("Integrations", systemImage: "arrow.triangle.2.circlepath") }
                .tag(SettingsWindow.Tab.integrations.rawValue)
            AboutTab()
                .tabItem { Label("About", systemImage: "info.circle") }
                .tag(SettingsWindow.Tab.about.rawValue)
        }
        .padding(20)
        .frame(minWidth: 540, minHeight: 420)
        .background(Palette.background)
        .preferredColorScheme(.dark)
    }
}
