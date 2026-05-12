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
    let repository: TimeEntryRepository?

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
            switch selection {
            case .today: TodayEntriesView(repository: repository)
            case .week:  WeekHistoryView(repository: repository)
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
}

// Placeholders — replaced in Tasks 8 and 9.
struct TodayEntriesView: View {
    let repository: TimeEntryRepository
    var body: some View { Text("Today").foregroundStyle(Palette.body) }
}
struct WeekHistoryView: View {
    let repository: TimeEntryRepository
    var body: some View { Text("This Week").foregroundStyle(Palette.body) }
}
