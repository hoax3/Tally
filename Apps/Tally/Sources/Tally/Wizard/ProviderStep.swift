import SwiftUI
import TallyStore

struct ProviderStep: View {
    @Bindable var settings: SettingsStore
    @State private var apiKey: String = ""
    private let keychain = KeychainStore()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("AI Provider")
                .font(.title2)
                .foregroundStyle(Palette.body)
            Text("Tally uses an LLM to suggest what you worked on each hour. Pick what fits your setup — you can change this later in Settings → AI.")
                .foregroundStyle(Palette.bodyDim)
                .font(.callout)

            Picker("", selection: $settings.settings.provider) {
                Text("Foundation Models (on-device, free)").tag(AppSettings.Provider.foundationModels)
                Text("Claude (paste API key)").tag(AppSettings.Provider.claude)
                Text("OpenAI (paste API key)").tag(AppSettings.Provider.openai)
                Text("Ollama (local server)").tag(AppSettings.Provider.ollama)
                Text("LM Studio (local server)").tag(AppSettings.Provider.lmStudio)
                Text("None — skip for now").tag(AppSettings.Provider.none)
            }
            .pickerStyle(.radioGroup)
            .labelsHidden()

            Text(providerExplanation)
                .font(.caption)
                .foregroundStyle(Palette.bodyDim)
                .padding(.top, 2)

            // Provider-specific input fields.
            switch settings.settings.provider {
            case .claude, .openai:
                SecureField("API key", text: $apiKey)
                    .textFieldStyle(.roundedBorder)
                Button("Save key to Keychain") {
                    let name = settings.settings.provider == .claude
                        ? ProviderResolver.claudeKeyName
                        : ProviderResolver.openAIKeyName
                    try? keychain.set(apiKey, forKey: name)
                }
                .tint(Palette.accent)
            case .ollama:
                LocalModelPicker(
                    provider: .ollama,
                    endpoint: settings.settings.ollamaEndpoint,
                    selectedModel: $settings.settings.ollamaModel
                )
                Text("Run `ollama serve` first. Models you've pulled show up in the dropdown.")
                    .font(.caption2)
                    .foregroundStyle(Palette.bodyDim)
            case .lmStudio:
                LocalModelPicker(
                    provider: .lmStudio,
                    endpoint: settings.settings.lmStudioEndpoint,
                    selectedModel: $settings.settings.lmStudioModel
                )
                Text("Open LM Studio, load a model, and start the server.")
                    .font(.caption2)
                    .foregroundStyle(Palette.bodyDim)
            case .foundationModels, .none:
                EmptyView()
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var providerExplanation: String {
        switch settings.settings.provider {
        case .foundationModels:
            return "Apple's on-device LLM (macOS 26 Tahoe). Free, fully private, no network. Quality is lower than Claude or GPT-4-class models."
        case .claude:
            return "Anthropic's hosted models. Strong instruction-following; you provide a Personal API key from https://console.anthropic.com."
        case .openai:
            return "OpenAI's hosted models (GPT-4o by default). You provide your own API key from https://platform.openai.com."
        case .ollama:
            return "Local LLM server. Free + private. Install Ollama from https://ollama.com and pull a model like gemma4, qwen2.5, or llama3.2."
        case .lmStudio:
            return "Local LLM server with a friendly GUI. Free + private. Download from https://lmstudio.ai, load a model, and start the server."
        case .none:
            return "Tally won't suggest anything — every hour you'll just see a free-text field. You can switch to an AI provider any time in Settings."
        }
    }
}
