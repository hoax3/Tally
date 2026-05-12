import SwiftUI
import AppKit
import EventKit
import UserNotifications
import ContextObservers

struct PermissionsStep: View {
    @Bindable var state: WizardState
    private let calendarObserver = CalendarObserver()
    private let windowReader = AccessibilityWindowReader()

    // Many AppKit permission APIs assert on a proper .app bundle and crash
    // when invoked from a bare `swift run` executable. Detect this and skip
    // those calls gracefully.
    private var isProperlyBundled: Bool {
        Bundle.main.bundlePath.hasSuffix(".app")
    }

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
                requestCalendar()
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
                requestNotifications()
            }
            if !isProperlyBundled {
                Text("Running unbundled: Calendar and Notifications permissions can only be requested from a packaged .app build. Continue and you can grant them later.")
                    .foregroundStyle(Palette.bodyDim)
                    .font(.footnote)
                    .padding(.top, 4)
            }
            Text("Status refreshes when you return to this window from System Settings.")
                .foregroundStyle(Palette.bodyFaint)
                .font(.footnote)
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear { refreshStatuses() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshStatuses()
        }
    }

    private func refreshStatuses() {
        state.calendarsAuthorized = (calendarObserver.authorizationState == .authorized)
        state.accessibilityAuthorized = windowReader.isTrusted
        guard isProperlyBundled else {
            state.notificationsAuthorized = false
            return
        }
        Task {
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            let authorized = settings.authorizationStatus == .authorized
                || settings.authorizationStatus == .provisional
            await MainActor.run { state.notificationsAuthorized = authorized }
        }
    }

    private func requestCalendar() {
        guard isProperlyBundled else {
            state.calendarsAuthorized = false
            return
        }
        Task {
            _ = try? await calendarObserver.requestAccess()
            await MainActor.run {
                state.calendarsAuthorized = (calendarObserver.authorizationState == .authorized)
            }
        }
    }

    private func requestNotifications() {
        guard isProperlyBundled else {
            state.notificationsAuthorized = false
            return
        }
        Task {
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            let authorized = settings.authorizationStatus == .authorized
                || settings.authorizationStatus == .provisional
            await MainActor.run { state.notificationsAuthorized = authorized }
        }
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
