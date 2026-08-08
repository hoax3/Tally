import SwiftUI
import AppKit
import TallyStore

enum MainPane: String, Hashable {
    case today, week, settings, manualEntry

    var label: String {
        switch self {
        case .today: "Today"
        case .week: "This Week"
        case .settings: "Settings"
        case .manualEntry: "Manual Entry"
        }
    }

    var systemImage: String {
        switch self {
        case .today: "sun.max.fill"
        case .week: "calendar"
        case .settings: "gearshape.fill"
        case .manualEntry: "plus"
        }
    }

    static let navPanes: [MainPane] = [.today, .week, .settings]
}

/// Shared mutable holder so AppDelegate / MainWindow can select a sidebar
/// pane and settings tab from outside SwiftUI.
@Observable
@MainActor
final class MainNavigationHolder {
    var pane: MainPane = .today
    var settingsTab: String = SettingsTab.general.rawValue
}

struct MainSplitView: View {
    @State private var showAccessibilityBanner = AccessibilityBannerState.shouldShow
    @Bindable var navigation: MainNavigationHolder
    @Bindable var historyRefresh: HistoryRefreshTrigger
    @Bindable var settings: SettingsStore
    let repository: TimeEntryRepository?

    init(
        repository: TimeEntryRepository?,
        historyRefresh: HistoryRefreshTrigger,
        settings: SettingsStore,
        navigation: MainNavigationHolder
    ) {
        self.repository = repository
        self.historyRefresh = historyRefresh
        self.settings = settings
        self.navigation = navigation
    }

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 200, ideal: 220, max: 280)
        } detail: {
            detail
                .background(Palette.background)
        }
        .preferredColorScheme(.dark)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Tally")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Palette.accent)
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 16)

            Button {
                navigation.pane = .manualEntry
            } label: {
                Label("Manual Entry", systemImage: "plus")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .foregroundStyle(
                        navigation.pane == .manualEntry ? Palette.accent : Palette.background
                    )
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(
                                navigation.pane == .manualEntry
                                    ? Palette.accent.opacity(0.14)
                                    : Palette.accent
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(
                                        navigation.pane == .manualEntry
                                            ? Palette.accent.opacity(0.35)
                                            : Color.clear,
                                        lineWidth: 1
                                    )
                            )
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 12)
            .padding(.bottom, 12)

            VStack(spacing: 2) {
                ForEach(MainPane.navPanes, id: \.self) { pane in
                    navRow(pane)
                }
            }
            .padding(.horizontal, 8)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Palette.background.opacity(0.92))
        .background(Palette.panel)
    }

    private func navRow(_ pane: MainPane) -> some View {
        let selected = navigation.pane == pane
        return Button {
            navigation.pane = pane
        } label: {
            Label(pane.label, systemImage: pane.systemImage)
                .font(.system(size: 13, weight: selected ? .semibold : .medium))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .foregroundStyle(selected ? Palette.accent : Palette.bodyDim)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(selected ? Palette.accent.opacity(0.14) : Color.clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private var detail: some View {
        switch navigation.pane {
        case .settings:
            SettingsRootView(settings: settings, navigation: navigation)
        case .manualEntry:
            if let repository {
                ManualEntryView(
                    repository: repository,
                    onSaved: {
                        historyRefresh.bump()
                        navigation.pane = .today
                    },
                    onCancel: {
                        navigation.pane = .today
                    }
                )
                .id("manual-entry") // fresh form each visit
            } else {
                loadingDetail
            }
        case .today, .week:
            if let repository {
                VStack(spacing: 0) {
                    if showAccessibilityBanner {
                        accessibilityBanner
                    }
                    HistoryView(
                        repository: repository,
                        mode: navigation.pane == .today ? .today : .week,
                        refreshTrigger: historyRefresh
                    )
                }
            } else {
                loadingDetail
            }
        }
    }

    private var loadingDetail: some View {
        VStack {
            ProgressView()
            Text("Loading…")
                .foregroundStyle(Palette.bodyDim)
                .padding(.top, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.background)
    }

    private var accessibilityBanner: some View {
        HStack {
            Text("Accessibility is off — window titles won't improve suggestions.")
                .font(.system(size: 11))
                .foregroundStyle(Palette.bodyDim)
            Spacer()
            Button("Open Settings") {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                    NSWorkspace.shared.open(url)
                }
            }
            .controlSize(.small)
            Button("Dismiss") {
                AccessibilityBannerState.dismiss()
                showAccessibilityBanner = false
            }
            .controlSize(.small)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Palette.panel)
    }
}
