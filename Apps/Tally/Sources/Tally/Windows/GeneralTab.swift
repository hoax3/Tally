import SwiftUI

struct GeneralTab: View {
    @Bindable var settings: SettingsStore

    var body: some View {
        Form {
            Section {
                Toggle("Launch at login", isOn: $settings.settings.launchAtLogin)
                Toggle("Use dynamic notch (notched Macs only)", isOn: $settings.settings.useDynamicNotch)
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
    }
}
