import SwiftUI
import TallyStore

struct AITab: View {
    @Bindable var settings: SettingsStore

    @State private var claudeKey: String = ""
    @State private var openAIKey: String = ""
    @State private var lastSavedNote: String?
    @State private var privacyPanelOpen: Bool = false

    private let keychain = KeychainStore()

    var body: some View {
        Form {
            Section("Provider") {
                Picker("LLM provider", selection: $settings.settings.provider) {
                    Text("Foundation Models (on-device, free)").tag(AppSettings.Provider.foundationModels)
                    Text("Claude (BYOK)").tag(AppSettings.Provider.claude)
                    Text("OpenAI (BYOK)").tag(AppSettings.Provider.openai)
                    Text("Ollama (local)").tag(AppSettings.Provider.ollama)
                    Text("None (free-text only)").tag(AppSettings.Provider.none)
                }
                .pickerStyle(.radioGroup)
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
                    TextField("Model", text: $settings.settings.ollamaModel)
                    TextField("Endpoint", text: $settings.settings.ollamaEndpoint)
                    Text("Default endpoint is http://localhost:11434/api/chat. Make sure `ollama serve` is running and the model is pulled (e.g. `ollama pull gemma4`).")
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
        .onAppear {
            // Only read the key for the currently-selected provider to avoid
            // unnecessary Keychain access prompts when the user is on Foundation
            // Models or otherwise hasn't configured a remote provider.
            switch settings.settings.provider {
            case .claude:
                claudeKey = (try? keychain.get(ProviderResolver.claudeKeyName)) ?? ""
            case .openai:
                openAIKey = (try? keychain.get(ProviderResolver.openAIKeyName)) ?? ""
            case .foundationModels, .ollama, .none:
                break
            }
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

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("What gets sent to the LLM")
                .font(.headline)
                .foregroundStyle(Palette.body)
            Text("Each hour, Tally sends a prompt describing the apps you used and any calendar events that overlapped that hour. Once a real check-in has fired, this panel will show the exact prompt + payload of the last LLM call. Until then, this preview is illustrative.")
                .font(.callout)
                .foregroundStyle(Palette.bodyDim)
            Divider()
            Text("Example prompt body").font(.subheadline).foregroundStyle(Palette.body)
            ScrollView {
                Text(#"""
                Hour: 2026-05-06T14:00:00Z – 2026-05-06T15:00:00Z
                Top apps this hour: Xcode (35 min), Slack (15 min), Safari (10 min)
                Calendar events overlapping: "Pairing on auth refactor"
                """#)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Palette.bodyDim)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
                .background(Palette.panel)
                .cornerRadius(6)
            }
            HStack {
                Spacer()
                Button("Close") { dismiss() }
            }
        }
        .padding(20)
        .frame(width: 500, height: 360)
        .background(Palette.background)
    }
}
