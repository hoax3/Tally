import SwiftUI
import TallyStore
import ExportSinks

struct IntegrationsTab: View {
    @Bindable var settings: SettingsStore

    @State private var pat: String = ""
    @State private var projects: [HarvestProject] = []
    @State private var loadStatus: LoadStatus = .idle
    @State private var lastSavedNote: String?
    @State private var newRuleApp: String = ""

    private let keychain = KeychainStore()

    private enum LoadStatus: Equatable {
        case idle, loading, loaded, failed(String)
    }

    // Connection state is derived from the cached `@State pat` (populated once
    // in onAppear) instead of calling `keychain.get` directly. SwiftUI evaluates
    // computed properties used inside `body` on every recompute, so reading the
    // Keychain here would issue many SecItemCopyMatching calls in rapid
    // succession and pop a TCC/Keychain prompt for each one — even after the
    // user clicked "Always Allow" — because the ACL grant from one prompt
    // hadn't fully committed before the next call arrived.
    private var isConnected: Bool {
        !pat.isEmpty && !settings.settings.harvestAccountID.isEmpty
    }

    var body: some View {
        Form {
            harvestSection
            mappingRulesSection
            comingSoonSection
            if let note = lastSavedNote {
                Text(note).foregroundStyle(Palette.bodyDim).font(.caption)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .onAppear {
            pat = (try? keychain.get(HarvestClient.patKeychainKey)) ?? ""
            if projects.isEmpty, loadStatus == .idle, isConnected {
                Task { await loadProjects() }
            }
        }
    }

    @ViewBuilder
    private var harvestSection: some View {
        Section("Harvest") {
            if isConnected {
                Label("Connected", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Palette.accent)
                Button("Disconnect", role: .destructive) { disconnect() }
            } else {
                TextField("Account ID", text: $settings.settings.harvestAccountID)
                SecureField("Personal Access Token", text: $pat)
                Button("Connect") { saveTokenAndConnect() }
                TextField("Contact email (User-Agent)", text: $settings.settings.harvestContactEmail)
            }

            if isConnected {
                Toggle("Auto-push on confirm", isOn: $settings.settings.harvestAutoPushEnabled)
                    .help("Send confirmed check-ins to Harvest automatically using your default project/task and mapping rules.")
                Text("When enabled, confirming a check-in immediately queues a Harvest export using mapping rules below.")
                    .font(.caption)
                    .foregroundStyle(Palette.bodyDim)
            }

            if isConnected {
                defaultProjectSection
            }
        }
    }

    @ViewBuilder
    private var defaultProjectSection: some View {
        if projects.isEmpty {
            TextField("Project ID", text: $settings.settings.harvestDefaultProjectID)
            TextField("Task ID", text: $settings.settings.harvestDefaultTaskID)
            HStack {
                Button("Load projects") { Task { await loadProjects() } }
                if case .loading = loadStatus { ProgressView().controlSize(.small) }
            }
        } else {
            Picker("Default project", selection: projectBinding) {
                Text("None").tag(Optional<Int64>.none)
                ForEach(projects) { p in
                    Text(projectLabel(p)).tag(Optional(p.id))
                }
            }
            .onChange(of: settings.settings.harvestDefaultProjectID) { _, _ in
                syncDefaultNames()
            }
            Picker("Default task", selection: taskBinding) {
                Text("None").tag(Optional<Int64>.none)
                if let project = selectedProject {
                    ForEach(project.tasks) { t in
                        Text(t.name).tag(Optional(t.id))
                    }
                }
            }
            .disabled(selectedProject == nil)
            .onChange(of: settings.settings.harvestDefaultTaskID) { _, _ in
                syncDefaultNames()
            }
            Button("Refresh projects") { Task { await loadProjects() } }
                .controlSize(.small)
        }
        if case .failed(let msg) = loadStatus {
            Text(msg).font(.caption).foregroundStyle(.red)
        }
    }

    private var mappingRulesSection: some View {
        Section("Mapping rules") {
            Text("When the dominant app during an hour matches, use that project/task instead of the default.")
                .font(.caption)
                .foregroundStyle(Palette.bodyDim)
            ForEach($settings.settings.harvestMappingRules) { $rule in
                VStack(alignment: .leading, spacing: 4) {
                    TextField("App name", text: $rule.frontApp)
                    HStack {
                        Text("Project \(rule.projectID)")
                        Text("Task \(rule.taskID)")
                    }
                    .font(.caption)
                    .foregroundStyle(Palette.bodyDim)
                    if !rule.projectName.isEmpty {
                        Text("\(rule.projectName) · \(rule.taskName)")
                            .font(.caption2)
                            .foregroundStyle(Palette.bodyFaint)
                    }
                }
            }
            .onDelete { indexSet in
                settings.settings.harvestMappingRules.remove(atOffsets: indexSet)
            }
            HStack {
                TextField("App to match (e.g. Xcode)", text: $newRuleApp)
                Button("Add rule") { addRule() }
                    .disabled(newRuleApp.trimmingCharacters(in: .whitespaces).isEmpty || selectedProject == nil)
            }
        }
    }

    private var comingSoonSection: some View {
        Section("More integrations") {
            Label("Toggl Track — coming later", systemImage: "clock.badge.questionmark")
                .foregroundStyle(Palette.bodyDim)
            Label("Clio — coming later", systemImage: "clock.badge.questionmark")
                .foregroundStyle(Palette.bodyDim)
        }
    }

    // MARK: - Bindings

    private var selectedProject: HarvestProject? {
        guard let pid = Int64(settings.settings.harvestDefaultProjectID) else { return nil }
        return projects.first { $0.id == pid }
    }

    private var projectBinding: Binding<Int64?> {
        Binding(
            get: { Int64(settings.settings.harvestDefaultProjectID) },
            set: { newID in
                settings.settings.harvestDefaultProjectID = newID.map(String.init) ?? ""
                if let newID,
                   let proj = projects.first(where: { $0.id == newID }),
                   !proj.tasks.contains(where: { $0.id == Int64(settings.settings.harvestDefaultTaskID) })
                {
                    settings.settings.harvestDefaultTaskID = proj.tasks.first.map { String($0.id) } ?? ""
                }
                syncDefaultNames()
            }
        )
    }

    private var taskBinding: Binding<Int64?> {
        Binding(
            get: { Int64(settings.settings.harvestDefaultTaskID) },
            set: { newID in
                settings.settings.harvestDefaultTaskID = newID.map(String.init) ?? ""
                syncDefaultNames()
            }
        )
    }

    private func syncDefaultNames() {
        guard let p = selectedProject,
              let tid = Int64(settings.settings.harvestDefaultTaskID),
              let task = p.tasks.first(where: { $0.id == tid })
        else { return }
        settings.settings.harvestDefaultProjectName = p.name
        settings.settings.harvestDefaultTaskName = task.name
    }

    // MARK: - Actions

    private func saveTokenAndConnect() {
        do {
            guard !pat.isEmpty else {
                lastSavedNote = "Paste a Personal Access Token first."
                return
            }
            try keychain.set(pat, forKey: HarvestClient.patKeychainKey)
            lastSavedNote = "Connected to Harvest."
            projects = []
            loadStatus = .idle
            Task { await loadProjects() }
        } catch {
            lastSavedNote = "Failed: \(error)"
        }
    }

    private func disconnect() {
        try? keychain.delete(HarvestClient.patKeychainKey)
        pat = ""
        settings.settings.harvestAccountID = ""
        settings.settings.harvestAutoPushEnabled = false
        projects = []
        lastSavedNote = "Disconnected."
    }

    private func addRule() {
        guard let project = selectedProject,
              let taskID = Int64(settings.settings.harvestDefaultTaskID),
              let task = project.tasks.first(where: { $0.id == taskID })
        else {
            lastSavedNote = "Set a default project and task first."
            return
        }
        let app = newRuleApp.trimmingCharacters(in: .whitespacesAndNewlines)
        settings.settings.harvestMappingRules.append(
            HarvestMappingRule(
                frontApp: app,
                projectID: String(project.id),
                taskID: String(task.id),
                projectName: project.name,
                taskName: task.name
            )
        )
        newRuleApp = ""
    }

    private func loadProjects() async {
        guard !pat.isEmpty, !settings.settings.harvestAccountID.isEmpty else {
            loadStatus = .failed("Connect to Harvest first.")
            return
        }
        loadStatus = .loading
        let client = HarvestClient(
            token: pat,
            accountID: settings.settings.harvestAccountID,
            contactEmail: settings.settings.harvestContactEmail
        )
        do {
            projects = try await client.listProjects()
            loadStatus = .loaded
            syncDefaultNames()
        } catch {
            loadStatus = .failed("Couldn't fetch projects: \(error)")
        }
    }

    private func projectLabel(_ p: HarvestProject) -> String {
        if let c = p.clientName, !c.isEmpty { return "\(c) — \(p.name)" }
        return p.name
    }
}
