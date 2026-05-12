import SwiftUI
import TallyStore

struct ProviderStep: View {
    @Bindable var settings: SettingsStore
    @State private var apiKey: String = ""
    private let keychain = KeychainStore()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("AI Provider")
                .font(.title2)
                .foregroundStyle(Palette.body)
            Text("Foundation Models runs on-device for free. You can switch to Claude or OpenAI later for higher-quality suggestions.")
                .foregroundStyle(Palette.bodyDim)
                .font(.callout)

            Picker("", selection: $settings.settings.provider) {
                Text("Foundation Models (on-device, free)").tag(AppSettings.Provider.foundationModels)
                Text("Claude (paste API key)").tag(AppSettings.Provider.claude)
                Text("OpenAI (paste API key)").tag(AppSettings.Provider.openai)
            }
            .pickerStyle(.radioGroup)
            .labelsHidden()

            if settings.settings.provider == .claude || settings.settings.provider == .openai {
                SecureField("API key", text: $apiKey)
                    .textFieldStyle(.roundedBorder)
                Button("Save key to Keychain") {
                    let name = settings.settings.provider == .claude
                        ? ProviderResolver.claudeKeyName
                        : ProviderResolver.openAIKeyName
                    try? keychain.set(apiKey, forKey: name)
                }
                .tint(Palette.accent)
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
