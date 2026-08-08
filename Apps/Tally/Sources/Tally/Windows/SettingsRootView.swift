import SwiftUI

enum SettingsTab: String {
    case general, schedule, ai, integrations, about
}

struct SettingsRootView: View {
    @Bindable var settings: SettingsStore
    @Bindable var navigation: MainNavigationHolder

    var body: some View {
        TabView(selection: $navigation.settingsTab) {
            GeneralTab(settings: settings)
                .tabItem { Label("General", systemImage: "gear") }
                .tag(SettingsTab.general.rawValue)
            ScheduleTab(settings: settings)
                .tabItem { Label("Schedule", systemImage: "calendar") }
                .tag(SettingsTab.schedule.rawValue)
            AITab(settings: settings)
                .tabItem { Label("AI", systemImage: "sparkles") }
                .tag(SettingsTab.ai.rawValue)
            IntegrationsTab(settings: settings)
                .tabItem { Label("Integrations", systemImage: "arrow.triangle.2.circlepath") }
                .tag(SettingsTab.integrations.rawValue)
            AboutTab()
                .tabItem { Label("About", systemImage: "info.circle") }
                .tag(SettingsTab.about.rawValue)
        }
        .padding(20)
        .frame(minWidth: 540, minHeight: 420)
        .background(Palette.background)
        .preferredColorScheme(.dark)
    }
}
