import SwiftUI
import TallyStore

struct IntegrationsTab: View {
    @Bindable var settings: SettingsStore

    @State private var pat: String = ""
    @State private var lastSavedNote: String?

    private let keychain = KeychainStore()

    var body: some View {
        Form {
            Section("Harvest") {
                TextField("Account ID", text: $settings.settings.harvestAccountID)
                SecureField("Personal Access Token", text: $pat)
                Button("Save token to Keychain") { saveToken() }
                TextField("Contact email (User-Agent)", text: $settings.settings.harvestContactEmail)
                Text("Harvest requires a contact email in the User-Agent header.")
                    .font(.caption)
                    .foregroundStyle(Palette.bodyDim)
            }
            Section("Default project") {
                TextField("Project ID", text: $settings.settings.harvestDefaultProjectID)
                TextField("Task ID", text: $settings.settings.harvestDefaultTaskID)
                Text("Every exported entry is logged against this project + task for now. Per-entry assignment is on the roadmap.")
                    .font(.caption)
                    .foregroundStyle(Palette.bodyDim)
            }
            if let note = lastSavedNote {
                Text(note).foregroundStyle(Palette.bodyDim).font(.caption)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .onAppear {
            pat = (try? keychain.get(HarvestClient.patKeychainKey)) ?? ""
        }
    }

    private func saveToken() {
        do {
            if pat.isEmpty {
                try keychain.delete(HarvestClient.patKeychainKey)
                lastSavedNote = "Cleared."
            } else {
                try keychain.set(pat, forKey: HarvestClient.patKeychainKey)
                lastSavedNote = "Saved to Keychain."
            }
        } catch {
            lastSavedNote = "Failed: \(error)"
        }
    }
}
