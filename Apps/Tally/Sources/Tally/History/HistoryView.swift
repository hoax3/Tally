import SwiftUI
import TallyKit
import TallyStore

struct HistoryView: View {
    enum Mode { case today, week }

    @State private var viewModel: HistoryViewModel
    let mode: Mode
    private let hourFormatter: DateFormatter

    init(repository: TimeEntryRepository, mode: Mode) {
        _viewModel = State(initialValue: HistoryViewModel(repository: repository))
        self.mode = mode
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        self.hourFormatter = f
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            entriesList
            totalRow
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Palette.background)
        .task {
            switch mode {
            case .today: await viewModel.loadToday()
            case .week:  await viewModel.loadThisWeek()
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(mode == .today
                 ? Date().formatted(date: .complete, time: .omitted)
                 : "This Week")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Palette.body)
            Text("\(viewModel.entries.count) ENTRIES")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(Palette.bodyFaint)
        }
        .padding(.bottom, 18)
    }

    private var entriesList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if mode == .today {
                    ForEach(viewModel.entries) { entry in
                        row(for: entry)
                        Divider().background(Palette.hairline)
                    }
                } else {
                    ForEach(viewModel.groupedByDay) { group in
                        dayHeader(group)
                        ForEach(group.entries) { entry in
                            row(for: entry)
                            Divider().background(Palette.hairline)
                        }
                    }
                }
            }
        }
    }

    private func dayHeader(_ group: HistoryViewModel.DayGroup) -> some View {
        HStack {
            Text(group.day.formatted(date: .abbreviated, time: .omitted).uppercased())
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(Palette.bodyFaint)
            Spacer()
            Text(String(format: "%.1fh", group.billableHours))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(Palette.accent)
        }
        .padding(.top, 14)
        .padding(.bottom, 4)
    }

    private func row(for entry: TimeEntry) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(hourFormatter.string(from: entry.hourStart))
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Palette.bodyFaint)
                .frame(width: 60, alignment: .leading)
            Text(entry.description)
                .font(.system(size: 12))
                .foregroundStyle(Palette.body)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(entry.billable ? "1.0h" : "—")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(entry.billable ? Palette.accent : Palette.bodyDim)
        }
        .padding(.vertical, 10)
    }

    private var totalRow: some View {
        HStack {
            Text("BILLABLE")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(Palette.bodyFaint)
            Spacer()
            Text(String(format: "%.1fh", viewModel.billableTotalHours))
                .font(.system(size: 13, design: .monospaced))
                .foregroundStyle(Palette.accent)
        }
        .padding(.top, 14)
        .overlay(alignment: .top) {
            Rectangle().fill(Palette.panel).frame(height: 1)
        }
    }
}
