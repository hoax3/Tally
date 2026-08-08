import SwiftUI
import TallyKit
import TallyStore

struct HistoryView: View {
    enum Mode { case today, week }

    @State private var viewModel: HistoryViewModel
    @State private var editingEntry: TimeEntry?
    let mode: Mode
    let refreshTrigger: HistoryRefreshTrigger
    private let hourFormatter: DateFormatter
    private let clock: any Clock

    init(
        repository: TimeEntryRepository,
        mode: Mode,
        refreshTrigger: HistoryRefreshTrigger,
        clock: any Clock = SystemClock()
    ) {
        _viewModel = State(initialValue: HistoryViewModel(repository: repository, clock: clock))
        self.mode = mode
        self.refreshTrigger = refreshTrigger
        self.clock = clock
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        self.hourFormatter = f
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                WeeklySummaryChart(
                    bars: viewModel.weekDayBars,
                    averageHours: viewModel.averageBillableHoursPerLoggedDay
                )
                activitySection
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Palette.background)
        .task(id: refreshTrigger.generation) {
            await reload()
        }
        .sheet(item: $editingEntry) { entry in
            EntryEditSheet(entry: entry) { updated in
                Task {
                    try? await viewModel.updateEntry(updated)
                    await reload()
                }
            }
        }
    }

    private func reload() async {
        switch mode {
        case .today: await viewModel.loadToday()
        case .week:  await viewModel.loadThisWeek()
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(greeting)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Palette.body)
            Rectangle()
                .fill(Color.white.opacity(0.12))
                .frame(width: 1, height: 16)
            HStack(spacing: 6) {
                Text(mode == .today ? "TODAY" : "THIS WEEK")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(Palette.bodyDim)
                Text(formatHours(viewModel.billableTotalHours))
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Palette.accent)
            }
            Spacer(minLength: 0)
        }
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: clock.now())
        switch hour {
        case 0..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        default: return "Good evening"
        }
    }

    private var activitySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(mode == .today ? "Today's Activity" : "This Week's Activity")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Palette.body)
                Spacer()
                Text("\(viewModel.entries.count) entries")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Palette.bodyFaint)
            }

            if viewModel.entries.isEmpty {
                emptyState
            } else if mode == .today {
                VStack(spacing: 8) {
                    ForEach(viewModel.entries) { entry in
                        activityCard(for: entry)
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(viewModel.groupedByDay) { group in
                        dayHeader(group)
                        VStack(spacing: 8) {
                            ForEach(group.entries) { entry in
                                activityCard(for: entry)
                            }
                        }
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(mode == .today ? "No entries yet today" : "No entries this week")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Palette.body)
            Text("When a check-in fires — or you log an hour from the menubar — it’ll show up here.")
                .font(.system(size: 12))
                .foregroundStyle(Palette.bodyDim)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    private func dayHeader(_ group: HistoryViewModel.DayGroup) -> some View {
        HStack {
            Text(group.day.formatted(date: .abbreviated, time: .omitted).uppercased())
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(Palette.bodyFaint)
            Spacer()
            Text(formatHours(group.billableHours))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(Palette.accent)
        }
    }

    private func activityCard(for entry: TimeEntry) -> some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                Circle()
                    .fill(Palette.accent.opacity(0.15))
                    .frame(width: 40, height: 40)
                Image(systemName: iconName(for: entry))
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Palette.accent)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(entry.description.isEmpty ? "(no description)" : entry.description)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.body)
                    .lineLimit(1)
                Text(timeRange(for: entry))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Palette.bodyDim)
                projectAndExportLine(for: entry)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(durationLabel(for: entry))
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .foregroundStyle(entry.billable ? Palette.body : Palette.bodyDim)
        }
        .padding(14)
        .background(cardBackground)
        .contentShape(Rectangle())
        .onTapGesture { editingEntry = entry }
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Palette.panel)
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.white.opacity(0.05), lineWidth: 1)
            )
    }

    private func timeRange(for entry: TimeEntry) -> String {
        "\(hourFormatter.string(from: entry.hourStart)) – \(hourFormatter.string(from: entry.hourEnd))"
    }

    private func durationLabel(for entry: TimeEntry) -> String {
        guard entry.billable else { return "—" }
        let hours = entry.hourEnd.timeIntervalSince(entry.hourStart) / 3600
        return formatHours(hours)
    }

    private func formatHours(_ hours: Double) -> String {
        let totalMinutes = Int((hours * 60).rounded())
        let h = totalMinutes / 60
        let m = totalMinutes % 60
        if m == 0 {
            return "\(h)h"
        }
        return String(format: "%dh %02dm", h, m)
    }

    private func iconName(for entry: TimeEntry) -> String {
        if entry.harvestEntryID != nil { return "arrow.triangle.2.circlepath" }
        if entry.status == .skipped { return "forward.fill" }
        if entry.status == .draft { return "pencil" }
        return "clock"
    }

    @ViewBuilder
    private func projectAndExportLine(for entry: TimeEntry) -> some View {
        if entry.harvestEntryID != nil {
            HStack(spacing: 6) {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 9))
                    Text("Harvest")
                        .font(.system(size: 9, design: .monospaced))
                }
                .foregroundStyle(Palette.accent)
                .padding(.horizontal, 5)
                .padding(.vertical, 1)
                .background(Palette.accent.opacity(0.12))
                .cornerRadius(3)
                if let project = entry.harvestProjectName {
                    Text(project)
                        .font(.system(size: 10))
                        .foregroundStyle(Palette.bodyDim)
                        .lineLimit(1)
                }
                if let task = entry.harvestTaskName {
                    Text("·")
                        .foregroundStyle(Palette.bodyFaint)
                    Text(task)
                        .font(.system(size: 10))
                        .foregroundStyle(Palette.bodyFaint)
                        .lineLimit(1)
                }
            }
        } else if entry.status == .skipped {
            Text("skipped")
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(Palette.bodyFaint)
        } else if entry.status == .draft {
            Text("draft")
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(Palette.bodyFaint)
        }
    }
}

private struct EntryEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var description: String
    @State private var billable: Bool
    @State private var status: TimeEntry.Status
    let entry: TimeEntry
    let onSave: (TimeEntry) -> Void

    init(entry: TimeEntry, onSave: @escaping (TimeEntry) -> Void) {
        self.entry = entry
        self.onSave = onSave
        _description = State(initialValue: entry.description)
        _billable = State(initialValue: entry.billable)
        _status = State(initialValue: entry.status)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Edit entry")
                .font(.headline)
                .foregroundStyle(Palette.body)
            TextField("Description", text: $description)
            Toggle("Billable", isOn: $billable)
            Picker("Status", selection: $status) {
                Text("Draft").tag(TimeEntry.Status.draft)
                Text("Confirmed").tag(TimeEntry.Status.confirmed)
                Text("Skipped").tag(TimeEntry.Status.skipped)
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Save") {
                    var updated = entry
                    updated.description = description
                    updated.billable = billable
                    updated.status = status
                    updated.updatedAt = Date()
                    onSave(updated)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 400)
        .background(Palette.background)
    }
}
