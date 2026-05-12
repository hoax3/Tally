import SwiftUI
import EventKit
import UserNotifications
import ContextObservers

struct PermissionsStep: View {
    @Bindable var state: WizardState
    private let calendarObserver = CalendarObserver()
    private let windowReader = AccessibilityWindowReader()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Permissions")
                .font(.title2)
                .foregroundStyle(Palette.body)
            permRow(
                label: "Calendar",
                explanation: "Reads events for hourly context.",
                granted: state.calendarsAuthorized
            ) {
                Task {
                    let granted = (try? await calendarObserver.requestAccess()) ?? false
                    await MainActor.run { state.calendarsAuthorized = granted }
                }
            }
            permRow(
                label: "Accessibility",
                explanation: "Reads frontmost window titles for richer suggestions.",
                granted: state.accessibilityAuthorized
            ) {
                windowReader.requestTrust()
                state.accessibilityAuthorized = windowReader.isTrusted
            }
            permRow(
                label: "Notifications",
                explanation: "Lets Tally surface check-ins outside of the notch.",
                granted: state.notificationsAuthorized
            ) {
                Task {
                    let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
                    await MainActor.run { state.notificationsAuthorized = granted }
                }
            }
            Text("All permissions are optional. You can skip any of them — Tally degrades gracefully.")
                .foregroundStyle(Palette.bodyFaint)
                .font(.footnote)
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private func permRow(
        label: String,
        explanation: String,
        granted: Bool,
        request: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 12) {
            Circle()
                .fill(granted ? Palette.accent : Palette.bodyFaint)
                .frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .foregroundStyle(Palette.body)
                    .font(.subheadline.weight(.semibold))
                Text(explanation)
                    .foregroundStyle(Palette.bodyDim)
                    .font(.caption)
            }
            Spacer()
            Button(granted ? "Granted" : "Request") { request() }
                .disabled(granted)
                .tint(Palette.accent)
        }
        .padding(.vertical, 4)
    }
}
