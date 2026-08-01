import SwiftUI

struct FirstRunWizard: View {
    @State private var state = WizardState()
    @Bindable var settings: SettingsStore
    var onComplete: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            controls
        }
        .frame(width: 520, height: 420)
        .background(Palette.background)
        .preferredColorScheme(.dark)
    }

    @ViewBuilder private var content: some View {
        switch state.step {
        case .welcome:     WelcomeStep()
        case .permissions: PermissionsStep(state: state)
        case .provider:    ProviderStep(settings: settings)
        case .workday:     WorkdayStep(settings: settings)
        case .done:        DoneStep()
        }
    }

    private var controls: some View {
        HStack {
            if state.step != .welcome && state.step != .done {
                Button("Back") { state.back() }
            }
            Spacer()
            Button(state.step == .done ? "Finish" : "Continue") {
                if state.step == .done {
                    settings.settings.hasCompletedFirstRun = true
                    onComplete()
                } else {
                    state.advance()
                }
            }
            .keyboardShortcut(.defaultAction)
            .tint(Palette.accent)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .background(Palette.panel)
    }
}

struct DoneStep: View {
    @State private var showHowItWorks = false

    var body: some View {
        VStack(spacing: 12) {
            Text("You're set.")
                .font(.title2)
                .foregroundStyle(Palette.body)
            Text("Your next check-in fires at the top of the hour during your workday.")
                .foregroundStyle(Palette.bodyDim)
                .multilineTextAlignment(.center)
            Button("How Tally works…") { showHowItWorks = true }
                .buttonStyle(.link)
            Divider().padding(.horizontal, 40)
            VStack(alignment: .leading, spacing: 6) {
                Text("Optional next steps")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.bodyDim)
                Text("• Connect Harvest for billable export — Settings → Integrations")
                    .font(.caption)
                    .foregroundStyle(Palette.bodyDim)
                Text("• Tweak AI provider or check-in cadence — Settings → AI / Schedule")
                    .font(.caption)
                    .foregroundStyle(Palette.bodyDim)
            }
            .padding(.top, 4)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(isPresented: $showHowItWorks) {
            HowTallyWorksView()
        }
    }
}
