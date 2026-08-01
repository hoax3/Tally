import SwiftUI
import AppKit

struct AboutTab: View {
    @State private var statusMessage: String?
    @State private var showHowItWorks = false

    private var versionString: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }

    var body: some View {
        Form {
            Section("Tally") {
                LabeledContent("Version", value: versionString)
                Button("How Tally works…") { showHowItWorks = true }
                Button("View releases on GitHub…") { UpdaterController.checkForUpdates() }
                Button("View on GitHub") { UpdaterController.openRepository() }
            }
            Section("Data") {
                Button("Reveal data folder in Finder") { DataAdministration.revealInFinder() }
                Button("Export all data…") { exportData() }
                Button("Delete all data…", role: .destructive) { confirmDelete() }
            }
            Section("Credits") {
                Text("Menubar icon: [Tally marks icons created by Rahul Kaklotar - Flaticon](https://www.flaticon.com/free-icons/tally-marks)")
                    .font(.caption)
                    .foregroundStyle(Palette.bodyDim)
                    .tint(Palette.accent)
            }
            if let statusMessage {
                Text(statusMessage)
                    .font(.caption)
                    .foregroundStyle(Palette.bodyDim)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .sheet(isPresented: $showHowItWorks) {
            HowTallyWorksView()
        }
    }

    private func exportData() {
        do {
            let url = try DataAdministration.exportAllData()
            NSWorkspace.shared.activateFileViewerSelecting([url])
            statusMessage = "Exported to \(url.lastPathComponent)"
        } catch {
            statusMessage = "Export failed: \(error.localizedDescription)"
        }
    }

    private func confirmDelete() {
        let alert = NSAlert()
        alert.messageText = "Delete all Tally data?"
        alert.informativeText = "This removes your local database. The app will need to restart to recreate an empty store."
        alert.alertStyle = .critical
        alert.addButton(withTitle: "Delete")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            try DataAdministration.deleteAllData()
            statusMessage = "Data deleted. Quit and relaunch Tally."
        } catch {
            statusMessage = "Delete failed: \(error.localizedDescription)"
        }
    }
}
