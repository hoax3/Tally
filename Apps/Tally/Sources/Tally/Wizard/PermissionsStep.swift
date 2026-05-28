import SwiftUI
import AppKit
import EventKit
import UserNotifications
import ContextObservers

struct PermissionsStep: View {
    @Bindable var state: WizardState
    private let calendarObserver = CalendarObserver()
    private let windowReader = AccessibilityWindowReader()

    @State private var calendarStatus: AuthState = .unknown
    @State private var accessibilityStatus: AuthState = .unknown
    @State private var notificationsStatus: AuthState = .unknown
    @State private var diagnostic: String = ""

    enum AuthState: Equatable {
        case unknown
        case notAsked
        case granted
        case denied
    }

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
                status: calendarStatus,
                request: requestCalendar,
                openSettings: { openPrefPane(.calendars) }
            )
            permRow(
                label: "Accessibility",
                explanation: "Reads frontmost window titles for richer suggestions.",
                status: accessibilityStatus,
                request: requestAccessibility,
                openSettings: { openPrefPane(.accessibility) }
            )
            permRow(
                label: "Notifications",
                explanation: "Lets Tally surface check-ins outside of the notch.",
                status: notificationsStatus,
                request: requestNotifications,
                openSettings: { openPrefPane(.notifications) }
            )

            if !isProperlyBundled {
                Text("Running unbundled — Calendar and Notifications can only be requested from a packaged .app. Use ./scripts/build-app.sh debug --open to build one.")
                    .foregroundStyle(Palette.bodyDim)
                    .font(.footnote)
                    .padding(.top, 4)
            }
            Text("If a permission still shows 'Request' after granting it: macOS caches code-signing identity per app. If Tally was rebuilt with a different signature, remove Tally from System Settings and re-add it.")
                .foregroundStyle(Palette.bodyFaint)
                .font(.footnote)
            HStack(spacing: 12) {
                Button("Re-check permissions") { refreshAll() }
                    .controlSize(.small)
                Button("Copy debug info") {
                    let info = buildDiagnostic()
                    diagnostic = info
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(info, forType: .string)
                }
                .controlSize(.small)
                if !diagnostic.isEmpty {
                    Text("Copied")
                        .font(.caption)
                        .foregroundStyle(Palette.accent)
                }
            }
            .padding(.top, 8)
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear { refreshAll() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshAll()
        }
    }

    // MARK: - Status refresh

    private func refreshAll() {
        calendarStatus = currentCalendarStatus()
        accessibilityStatus = currentAccessibilityStatus()
        refreshNotificationsStatus()
        propagateToWizardState()
    }

    private func currentCalendarStatus() -> AuthState {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .notDetermined:                return .notAsked
        case .fullAccess, .writeOnly:       return .granted
        case .denied, .restricted:          return .denied
        @unknown default:                   return .notAsked
        }
    }

    private func currentAccessibilityStatus() -> AuthState {
        // AX has no "denied" state via the API — once the user has been to
        // System Settings (or via requestTrust), it's either trusted or not.
        // We can't distinguish "never asked" from "asked, not added" — treat
        // the not-trusted case as .notAsked so the button stays actionable.
        windowReader.isTrusted ? .granted : .notAsked
    }

    private func refreshNotificationsStatus() {
        guard isProperlyBundled else {
            notificationsStatus = .notAsked
            return
        }
        Task {
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            let mapped: AuthState
            switch settings.authorizationStatus {
            case .notDetermined:                    mapped = .notAsked
            case .authorized, .provisional, .ephemeral: mapped = .granted
            case .denied:                           mapped = .denied
            @unknown default:                       mapped = .notAsked
            }
            await MainActor.run {
                notificationsStatus = mapped
                propagateToWizardState()
            }
        }
    }

    private func propagateToWizardState() {
        state.calendarsAuthorized = (calendarStatus == .granted)
        state.accessibilityAuthorized = (accessibilityStatus == .granted)
        state.notificationsAuthorized = (notificationsStatus == .granted)
    }

    // MARK: - Requests

    private func requestCalendar() {
        guard isProperlyBundled else { return }
        Task {
            _ = try? await calendarObserver.requestAccess()
            await MainActor.run { refreshAll() }
        }
    }

    private func requestAccessibility() {
        windowReader.requestTrust()
        // requestTrust just opens the prompt; the actual grant happens in
        // System Settings → Privacy → Accessibility. didBecomeActiveNotification
        // will refresh when the user returns.
    }

    private func requestNotifications() {
        guard isProperlyBundled else { return }
        Task {
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
            refreshNotificationsStatus()
        }
    }

    // MARK: - Settings pane links

    private enum PrefPane {
        case calendars, accessibility, notifications
        var urlString: String {
            switch self {
            case .calendars:       return "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars"
            case .accessibility:   return "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
            case .notifications:   return "x-apple.systempreferences:com.apple.preference.notifications"
            }
        }
    }

    private func openPrefPane(_ pane: PrefPane) {
        guard let url = URL(string: pane.urlString) else { return }
        NSWorkspace.shared.open(url)
    }

    // MARK: - Diagnostic

    private func buildDiagnostic() -> String {
        let bundleID = Bundle.main.bundleIdentifier ?? "(nil)"
        let bundlePath = Bundle.main.bundlePath
        let calendarRaw = calendarObserver.rawAuthorizationStatusDescription
        let axTrusted = windowReader.isTrusted
        var lines: [String] = []
        lines.append("Tally diagnostic")
        lines.append("bundleIdentifier: \(bundleID)")
        lines.append("bundlePath: \(bundlePath)")
        lines.append("isProperlyBundled (heuristic): \(isProperlyBundled)")
        lines.append("EKEventStore.authorizationStatus: \(calendarRaw)")
        lines.append("AXIsProcessTrusted: \(axTrusted)")
        return lines.joined(separator: "\n")
    }

    // MARK: - Row

    @ViewBuilder
    private func permRow(
        label: String,
        explanation: String,
        status: AuthState,
        request: @escaping () -> Void,
        openSettings: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 12) {
            Circle()
                .fill(dotColor(for: status))
                .frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .foregroundStyle(Palette.body)
                    .font(.subheadline.weight(.semibold))
                Text(explanation)
                    .foregroundStyle(Palette.bodyDim)
                    .font(.caption)
                if status == .denied {
                    Text("Previously denied — change in System Settings.")
                        .foregroundStyle(Color.orange)
                        .font(.caption2)
                }
            }
            Spacer()
            actionButton(for: status, request: request, openSettings: openSettings)
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private func actionButton(
        for status: AuthState,
        request: @escaping () -> Void,
        openSettings: @escaping () -> Void
    ) -> some View {
        switch status {
        case .granted:
            Text("Granted")
                .font(.caption)
                .foregroundStyle(Palette.accent)
        case .denied:
            Button("Open Settings") { openSettings() }
                .tint(.orange)
        case .notAsked, .unknown:
            Button("Request") { request() }
                .tint(Palette.accent)
        }
    }

    private func dotColor(for status: AuthState) -> Color {
        switch status {
        case .granted:                  return Palette.accent
        case .denied:                   return .orange
        case .notAsked, .unknown:       return Palette.bodyFaint
        }
    }
}
