import SwiftUI

/// Short orientation sheet: what Tally does, what it sees, where data lives.
struct HowTallyWorksView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("How Tally works")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Palette.body)

                section(
                    title: "What it does",
                    body: "Tally lives in your menubar and asks what you worked on during each hour of your workday. You pick a suggestion, type your own, or skip — usually in a few seconds."
                )
                section(
                    title: "What it sees",
                    body: "Optionally: the frontmost app name, window titles (if Accessibility is on), and calendar event titles that overlap that hour. You control each of these in Settings → AI. Nothing leaves your Mac unless you choose a cloud LLM and confirm a check-in."
                )
                section(
                    title: "Where data lives",
                    body: "Everything is stored locally in ~/Library/Application Support/Tally/. API keys stay in the Keychain. Use About → Reveal data folder, Export, or Delete all data anytime."
                )
                section(
                    title: "How to turn things off",
                    body: "Pause check-ins by narrowing your workday, adding quiet windows, or quitting Tally from the menubar. Disable the morning brief or Harvest auto-push in Settings when you don’t need them."
                )

                HStack {
                    Spacer()
                    Button("Got it") { dismiss() }
                        .keyboardShortcut(.defaultAction)
                        .tint(Palette.accent)
                }
            }
            .padding(28)
        }
        .frame(width: 480, height: 420)
        .background(Palette.background)
        .preferredColorScheme(.dark)
    }

    private func section(title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Palette.body)
            Text(body)
                .font(.body)
                .foregroundStyle(Palette.bodyDim)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
