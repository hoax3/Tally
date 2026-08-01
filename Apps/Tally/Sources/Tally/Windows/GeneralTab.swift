import SwiftUI

struct GeneralTab: View {
    @Bindable var settings: SettingsStore

    var body: some View {
        Form {
            Section {
                Toggle("Launch at login", isOn: $settings.settings.launchAtLogin)
                    .help("Start Tally automatically when you log in to your Mac.")
                    .onChange(of: settings.settings.launchAtLogin) { _, enabled in
                        LoginItemService.setEnabled(enabled)
                    }
                Toggle("Show menubar icon", isOn: $settings.settings.showMenubarIcon)
                    .help("Hide the menubar icon if you prefer to reopen Tally from Finder. Check-ins still fire.")
                if settings.settings.showMenubarIcon {
                    Picker("Icon style", selection: $settings.settings.menubarIconStyle) {
                        Text("Tally mark").tag(AppSettings.MenubarIconStyle.tally)
                        Text("Clock").tag(AppSettings.MenubarIconStyle.clock)
                        Text("Dot").tag(AppSettings.MenubarIconStyle.dot)
                    }
                    .help("Appearance of the menubar status item.")
                }
            }
            Section("Audio") {
                Picker("Sound on check-in", selection: $settings.settings.sound) {
                    Text("Tick").tag(AppSettings.SoundOption.tick)
                    Text("Soft chime").tag(AppSettings.SoundOption.chime)
                    Text("Off").tag(AppSettings.SoundOption.off)
                }
            }
            Section("Appearance") {
                Picker("Theme", selection: $settings.settings.theme) {
                    Text("System").tag(AppSettings.Theme.auto)
                    Text("Dark").tag(AppSettings.Theme.dark)
                    Text("Light").tag(AppSettings.Theme.light)
                }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .onAppear {
            if settings.settings.launchAtLogin != LoginItemService.isEnabled {
                LoginItemService.setEnabled(settings.settings.launchAtLogin)
            }
        }
    }
}
