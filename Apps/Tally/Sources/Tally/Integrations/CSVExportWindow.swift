import AppKit
import SwiftUI
import TallyKit
import TallyStore
import UniformTypeIdentifiers

@MainActor
final class CSVExportWindow: NSWindowController {
    convenience init(repository: TimeEntryRepository) {
        let view = CSVExportView(repository: repository)
        let hosting = NSHostingController(rootView: view)
        let window = NSWindow(contentViewController: hosting)
        window.title = "Export to CSV"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 460, height: 360))
        window.center()
        self.init(window: window)
    }

    func show() {
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

struct CSVExportView: View {
    let repository: TimeEntryRepository

    enum RangePreset: String, CaseIterable, Identifiable {
        case today, week, month, custom
        var id: String { rawValue }
        var label: String {
            switch self {
            case .today: return "Today"
            case .week: return "This Week"
            case .month: return "This Month"
            case .custom: return "Custom"
            }
        }
    }

    @State private var preset: RangePreset = .week
    @State private var customStart: Date = Calendar.current.startOfDay(for: Date())
    @State private var customEnd: Date = Date()
    @State private var includeSkipped: Bool = false
    @State private var includeNonBillable: Bool = true
    @State private var preview: PreviewState = .loading

    @Environment(\.dismiss) private var dismiss

    private enum PreviewState: Equatable {
        case loading
        case ready(rowCount: Int, billableHours: Double)
        case failed(String)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            Form {
                Picker("Range", selection: $preset) {
                    ForEach(RangePreset.allCases) { p in
                        Text(p.label).tag(p)
                    }
                }
                .pickerStyle(.segmented)
                if preset == .custom {
                    DatePicker("From", selection: $customStart, displayedComponents: .date)
                    DatePicker("To", selection: $customEnd, in: customStart..., displayedComponents: .date)
                }
                Toggle("Include skipped entries", isOn: $includeSkipped)
                Toggle("Include non-billable entries", isOn: $includeNonBillable)
            }
            .formStyle(.grouped)
            summary
            Spacer(minLength: 0)
            footer
        }
        .padding(20)
        .frame(minWidth: 440, minHeight: 320)
        .background(Palette.background)
        .preferredColorScheme(.dark)
        .onAppear { Task { await refreshPreview() } }
        .onChange(of: preset) { _, _ in Task { await refreshPreview() } }
        .onChange(of: customStart) { _, _ in Task { await refreshPreview() } }
        .onChange(of: customEnd) { _, _ in Task { await refreshPreview() } }
        .onChange(of: includeSkipped) { _, _ in Task { await refreshPreview() } }
        .onChange(of: includeNonBillable) { _, _ in Task { await refreshPreview() } }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Export entries to CSV")
                .font(.headline)
                .foregroundStyle(Palette.body)
            Text("One row per entry. Includes Harvest project/task if exported.")
                .font(.caption)
                .foregroundStyle(Palette.bodyDim)
        }
    }

    @ViewBuilder
    private var summary: some View {
        switch preview {
        case .loading:
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("Loading preview…").font(.caption).foregroundStyle(Palette.bodyDim)
            }
        case .ready(let count, let billable):
            HStack {
                Image(systemName: "doc.text")
                    .foregroundStyle(Palette.accent)
                Text("\(count) \(count == 1 ? "row" : "rows") · \(String(format: "%.1fh", billable)) billable")
                    .font(.caption)
                    .foregroundStyle(Palette.bodyDim)
            }
        case .failed(let msg):
            Text(msg).font(.caption).foregroundStyle(.red)
        }
    }

    private var footer: some View {
        HStack {
            Spacer()
            Button("Cancel") { dismiss() }
                .keyboardShortcut(.escape, modifiers: [])
            Button(action: exportTapped) { Text("Export…") }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(rowCount == 0)
        }
    }

    // MARK: - Range resolution

    private func resolvedRange() -> Range<Date> {
        let cal = Calendar.current
        let now = Date()
        switch preset {
        case .today:
            let start = cal.startOfDay(for: now)
            return start..<(cal.date(byAdding: .day, value: 1, to: start) ?? now)
        case .week:
            let start = cal.dateInterval(of: .weekOfYear, for: now)?.start
                ?? cal.startOfDay(for: now)
            let end = cal.date(byAdding: .weekOfYear, value: 1, to: start) ?? now
            return start..<end
        case .month:
            let start = cal.dateInterval(of: .month, for: now)?.start
                ?? cal.startOfDay(for: now)
            let end = cal.date(byAdding: .month, value: 1, to: start) ?? now
            return start..<end
        case .custom:
            let start = cal.startOfDay(for: customStart)
            let endExclusive = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: customEnd)) ?? customEnd
            return start..<endExclusive
        }
    }

    private func filter(_ entries: [TimeEntry]) -> [TimeEntry] {
        entries.filter { entry in
            if !includeSkipped && entry.status == .skipped { return false }
            if !includeNonBillable && !entry.billable { return false }
            return true
        }
    }

    private var rowCount: Int {
        if case .ready(let n, _) = preview { return n }
        return 0
    }

    // MARK: - Preview

    private func refreshPreview() async {
        preview = .loading
        do {
            let raw = try await repository.fetch(in: resolvedRange())
            let filtered = filter(raw)
            let billable = filtered
                .filter { $0.billable }
                .reduce(0.0) { $0 + $1.hourEnd.timeIntervalSince($1.hourStart) / 3600.0 }
            preview = .ready(rowCount: filtered.count, billableHours: billable)
        } catch {
            preview = .failed("Couldn't load entries: \(error)")
        }
    }

    // MARK: - Save

    private func exportTapped() {
        Task { @MainActor in
            do {
                let raw = try await repository.fetch(in: resolvedRange())
                let filtered = filter(raw)
                let csv = CSVExporter.format(filtered)
                guard let url = await savePanel() else { return }
                try csv.write(to: url, atomically: true, encoding: .utf8)
                dismiss()
            } catch {
                preview = .failed("Export failed: \(error)")
            }
        }
    }

    private func savePanel() async -> URL? {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType.commaSeparatedText]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = suggestedFilename()
        let response = await panel.beginAsyncModal()
        return response == .OK ? panel.url : nil
    }

    private func suggestedFilename() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        let range = resolvedRange()
        let start = f.string(from: range.lowerBound)
        // exclusive upper bound — subtract 1 sec for display purposes
        let endDate = range.upperBound.addingTimeInterval(-1)
        let end = f.string(from: endDate)
        if start == end {
            return "tally-\(start).csv"
        }
        return "tally-\(start)-to-\(end).csv"
    }
}

extension NSSavePanel {
    fileprivate func beginAsyncModal() async -> NSApplication.ModalResponse {
        await withCheckedContinuation { (cont: CheckedContinuation<NSApplication.ModalResponse, Never>) in
            self.begin { response in cont.resume(returning: response) }
        }
    }
}
