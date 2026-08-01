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

    init(repository: TimeEntryRepository, mode: Mode, refreshTrigger: HistoryRefreshTrigger) {
        _viewModel = State(initialValue: HistoryViewModel(repository: repository))
        self.mode = mode
        self.refreshTrigger = refreshTrigger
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
                if viewModel.entries.isEmpty {
                    emptyState
                } else if mode == .today {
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
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity, alignment: .leading)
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
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.description.isEmpty ? "(no description)" : entry.description)
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.body)
                projectAndExportLine(for: entry)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(entry.billable ? "1.0h" : "—")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(entry.billable ? Palette.accent : Palette.bodyDim)
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .onTapGesture { editingEntry = entry }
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
