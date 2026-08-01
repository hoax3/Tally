import SwiftUI
import TallyStore
import SuggestionEngine

struct AITab: View {
    @Bindable var settings: SettingsStore

    @State private var claudeKey: String = ""
    @State private var openAIKey: String = ""
    @State private var lastSavedNote: String?
    @State private var privacyPanelOpen: Bool = false
    @State private var foundationModelsAvailability: FoundationModelsAvailability?

    private let keychain = KeychainStore()

    private var showsFoundationModelsStatus: Bool {
        switch settings.settings.provider {
        case .foundationModels, .none:
            return true
        default:
            return false
        }
    }

    var body: some View {
        Form {
            Section("Provider") {
                Picker("LLM provider", selection: $settings.settings.provider) {
                    Text("Foundation Models (on-device, free)").tag(AppSettings.Provider.foundationModels)
                    Text("Claude (BYOK)").tag(AppSettings.Provider.claude)
                    Text("OpenAI (BYOK)").tag(AppSettings.Provider.openai)
                    Text("Ollama (local)").tag(AppSettings.Provider.ollama)
                    Text("LM Studio (local)").tag(AppSettings.Provider.lmStudio)
                    Text("None (free-text only)").tag(AppSettings.Provider.none)
                }
                .pickerStyle(.radioGroup)
                .help("Who writes check-in suggestions. Local options never send prompts off your Mac.")
                if showsFoundationModelsStatus, let availability = foundationModelsAvailability {
                    Text(Self.foundationModelsStatusMessage(availability))
                        .font(.caption)
                        .foregroundStyle(
                            availability == .available ? Palette.bodyDim : Palette.body
                        )
                        .padding(.top, 4)
                }
            }
            if settings.settings.provider == .claude {
                Section("Claude API key") {
                    SecureField("sk-…", text: $claudeKey)
                    Button("Save key") { saveKey(claudeKey, name: ProviderResolver.claudeKeyName) }
                }
            }
            if settings.settings.provider == .openai {
                Section("OpenAI API key") {
                    SecureField("sk-…", text: $openAIKey)
                    Button("Save key") { saveKey(openAIKey, name: ProviderResolver.openAIKeyName) }
                }
            }
            if settings.settings.provider == .ollama {
                Section("Ollama") {
                    TextField("Endpoint", text: $settings.settings.ollamaEndpoint)
                    LocalModelPicker(
                        provider: .ollama,
                        endpoint: settings.settings.ollamaEndpoint,
                        selectedModel: $settings.settings.ollamaModel
                    )
                    Text("Default endpoint is http://localhost:11434/api/chat. The model dropdown lists what you've pulled with `ollama pull`.")
                        .font(.caption)
                        .foregroundStyle(Palette.bodyDim)
                }
            }
            if settings.settings.provider == .lmStudio {
                Section("LM Studio") {
                    TextField("Endpoint", text: $settings.settings.lmStudioEndpoint)
                    LocalModelPicker(
                        provider: .lmStudio,
                        endpoint: settings.settings.lmStudioEndpoint,
                        selectedModel: $settings.settings.lmStudioModel
                    )
                    Text("Default endpoint is http://localhost:1234/v1/chat/completions. The dropdown lists models currently loaded in LM Studio.")
                        .font(.caption)
                        .foregroundStyle(Palette.bodyDim)
                }
            }
            Section("Suggestions") {
                Picker("Count", selection: $settings.settings.suggestionCount) {
                    Text("1").tag(1); Text("2").tag(2); Text("3").tag(3)
                }
                Picker("Style", selection: $settings.settings.promptStyle) {
                    Text("Terse").tag(AppSettings.PromptStyle.terse)
                    Text("Descriptive").tag(AppSettings.PromptStyle.descriptive)
                    Text("Verbatim").tag(AppSettings.PromptStyle.verbatim)
                }
                Toggle("Include calendar event titles", isOn: $settings.settings.includeCalendarTitles)
                Toggle("Include window titles (requires Accessibility)", isOn: $settings.settings.includeWindowTitles)
            }
            Section("Privacy") {
                Button("Show me what gets sent →") { privacyPanelOpen = true }
            }
            if let note = lastSavedNote {
                Text(note).foregroundStyle(Palette.bodyDim).font(.caption)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .sheet(isPresented: $privacyPanelOpen) {
            PrivacyPanel()
        }
        .onAppear { refreshProviderFields() }
        .onChange(of: settings.settings.provider) { _, _ in refreshProviderFields() }
    }

    private func refreshProviderFields() {
        if showsFoundationModelsStatus {
            foundationModelsAvailability = FoundationModelsStatus.current()
        } else {
            foundationModelsAvailability = nil
        }
        switch settings.settings.provider {
        case .claude:
            claudeKey = (try? keychain.get(ProviderResolver.claudeKeyName)) ?? ""
        case .openai:
            openAIKey = (try? keychain.get(ProviderResolver.openAIKeyName)) ?? ""
        case .foundationModels, .ollama, .lmStudio, .none:
            break
        }
    }

    private static func foundationModelsStatusMessage(_ availability: FoundationModelsAvailability) -> String {
        switch availability {
        case .available:
            return "Apple Intelligence is ready on this Mac."
        case .appleIntelligenceNotEnabled:
            return "Turn on Apple Intelligence in System Settings to use on-device suggestions."
        case .deviceNotEligible:
            return "This Mac doesn't support Apple Intelligence."
        case .modelNotReady:
            return "On-device model is still downloading or preparing…"
        case .unavailable(let reason):
            return "On-device model unavailable: \(reason)"
        case .notSupportedOnPlatform:
            return "On-device model requires macOS 26 with Apple Intelligence."
        }
    }

    private func saveKey(_ value: String, name: String) {
        do {
            if value.isEmpty {
                try keychain.delete(name)
                lastSavedNote = "Cleared."
            } else {
                try keychain.set(value, forKey: name)
                lastSavedNote = "Saved to Keychain."
            }
        } catch {
            lastSavedNote = "Failed: \(error)"
        }
    }
}

struct PrivacyPanel: View {
    @Environment(\.dismiss) private var dismiss
    @State private var record: LastLLMCallStore.Record?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("What gets sent to the LLM")
                .font(.headline)
                .foregroundStyle(Palette.body)
            Text("Each hour, Tally sends a prompt describing the apps you used and any calendar events that overlapped that hour.")
                .font(.callout)
                .foregroundStyle(Palette.bodyDim)
            Divider()
            if let record {
                Text("Last call · \(record.providerID)")
                    .font(.subheadline)
                    .foregroundStyle(Palette.body)
                Text("System prompt").font(.caption).foregroundStyle(Palette.bodyFaint)
                monospacedBlock(record.request.systemPrompt)
                Text("User prompt").font(.caption).foregroundStyle(Palette.bodyFaint)
                monospacedBlock(record.request.userPrompt)
                Text("Model response (preview)").font(.caption).foregroundStyle(Palette.bodyFaint)
                monospacedBlock(record.responsePreview)
            } else {
                Text("No LLM call yet")
                    .font(.subheadline)
                    .foregroundStyle(Palette.bodyDim)
                Text("Trigger a real check-in from the menubar to populate this panel.")
                    .font(.callout)
                    .foregroundStyle(Palette.bodyFaint)
            }
            HStack {
                Spacer()
                Button("Close") { dismiss() }
            }
        }
        .padding(20)
        .frame(width: 520, height: 420)
        .background(Palette.background)
        .task { record = await LastLLMCallStore.shared.current() }
    }

    private func monospacedBlock(_ text: String) -> some View {
        ScrollView {
            Text(text)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Palette.bodyDim)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
                .background(Palette.panel)
                .cornerRadius(6)
        }
        .frame(maxHeight: 100)
    }
}
