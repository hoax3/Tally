import SwiftUI
import TallyStore

enum MainPane: String, CaseIterable, Hashable {
    case today, week

    var label: String {
        switch self {
        case .today: "Today"
        case .week: "This Week"
        }
    }
}

struct MainSplitView: View {
    @State private var selection: MainPane = .today
    @State private var showAccessibilityBanner = AccessibilityBannerState.shouldShow
    @Bindable var historyRefresh: HistoryRefreshTrigger
    let repository: TimeEntryRepository?

    init(repository: TimeEntryRepository?, historyRefresh: HistoryRefreshTrigger) {
        self.repository = repository
        self.historyRefresh = historyRefresh
    }

    var body: some View {
        NavigationSplitView {
            sidebar
                .frame(minWidth: 180)
                .background(Palette.background)
        } detail: {
            detail
                .background(Palette.background)
        }
        .preferredColorScheme(.dark)
    }

    private var sidebar: some View {
        List(selection: $selection) {
            Section {
                ForEach(MainPane.allCases, id: \.self) { pane in
                    Text(pane.label)
                        .foregroundStyle(Palette.body)
                        .tag(pane)
                }
            } header: {
                Text("HISTORY")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Palette.bodyFaint)
            }
        }
        .listStyle(.sidebar)
    }

    @ViewBuilder private var detail: some View {
        if let repository {
            VStack(spacing: 0) {
                if showAccessibilityBanner {
                    accessibilityBanner
                }
                switch selection {
                case .today:
                    HistoryView(
                        repository: repository,
                        mode: .today,
                        refreshTrigger: historyRefresh
                    )
                case .week:
                    HistoryView(
                        repository: repository,
                        mode: .week,
                        refreshTrigger: historyRefresh
                    )
                }
            }
        } else {
            VStack {
                ProgressView()
                Text("Loading…")
                    .foregroundStyle(Palette.bodyDim)
                    .padding(.top, 8)
            }
        }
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
