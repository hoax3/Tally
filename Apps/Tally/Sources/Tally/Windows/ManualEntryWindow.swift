import AppKit
import SwiftUI
import TallyKit
import TallyStore

@MainActor
final class ManualEntryWindow: NSWindowController {
    convenience init(
        repository: TimeEntryRepository,
        onSaved: @escaping () -> Void
    ) {
        let view = ManualEntryView(repository: repository, onSaved: onSaved)
        let hosting = NSHostingController(rootView: view)
        let window = NSWindow(contentViewController: hosting)
        window.title = "Log Hour Manually"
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

struct ManualEntryView: View {
    let repository: TimeEntryRepository
    var onSaved: () -> Void

    @State private var day: Date = Calendar.current.startOfDay(for: Date())
    @State private var hour: Int = Calendar.current.component(.hour, from: Date())
    @State private var description: String = ""
    @State private var billable: Bool = true
    @State private var status: SaveStatus = .idle
    @State private var existingEntryNotice: String?

    @Environment(\.dismiss) private var dismiss

    private enum SaveStatus: Equatable {
        case idle
        case saving
        case failed(String)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            Form {
                DatePicker(
                    "Date",
                    selection: $day,
                    in: ...Date(),
                    displayedComponents: .date
                )
                Picker("Hour", selection: $hour) {
                    ForEach(selectableHours, id: \.self) { h in
                        Text(hourLabel(h)).tag(h)
                    }
                }
                if let notice = existingEntryNotice {
                    HStack(spacing: 6) {
                        Image(systemName: "info.circle")
                            .foregroundStyle(Palette.accent)
                        Text(notice)
                            .font(.caption)
                            .foregroundStyle(Palette.bodyDim)
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Description")
                        .font(.caption)
                        .foregroundStyle(Palette.bodyDim)
                    TextEditor(text: $description)
                        .font(.system(size: 13))
                        .frame(minHeight: 70, maxHeight: 120)
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(Color.white.opacity(0.12), lineWidth: 1)
                        )
                }
                Toggle("Billable", isOn: $billable)
            }
            .formStyle(.grouped)
            footer
        }
        .padding(20)
        .frame(minWidth: 420, minHeight: 320)
        .background(Palette.background)
        .preferredColorScheme(.dark)
        .onAppear { refreshExistingNotice() }
        .onChange(of: day) { _, _ in refreshExistingNotice() }
        .onChange(of: hour) { _, _ in refreshExistingNotice() }
    }

    // MARK: - Subviews

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Log an entry")
                .font(.headline)
                .foregroundStyle(Palette.body)
            Text("Use this for hours you forgot to log — replaces any existing entry at the same hour.")
                .font(.caption)
                .foregroundStyle(Palette.bodyDim)
        }
    }

    private var footer: some View {
        HStack {
            if case .failed(let msg) = status {
                Text(msg)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            Spacer()
            Button("Cancel") { dismiss() }
                .keyboardShortcut(.escape, modifiers: [])
            Button(action: save) {
                if case .saving = status {
                    ProgressView().controlSize(.small)
                } else {
                    Text("Save")
                }
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.return, modifiers: .command)
            .disabled(description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || status == .saving)
        }
    }

    // MARK: - Hour list

    /// Hours selectable for the chosen day. Future hours on today are
    /// excluded so users can't log time that hasn't happened yet.
    private var selectableHours: [Int] {
        let cal = Calendar.current
        let now = Date()
        if cal.isDate(day, inSameDayAs: now) {
            let currentHour = cal.component(.hour, from: now)
            return Array(0...currentHour)
        }
        return Array(0..<24)
    }

    private func hourLabel(_ h: Int) -> String {
        var comps = DateComponents()
        comps.hour = h
        let cal = Calendar.current
        guard let date = cal.date(from: comps) else { return "\(h):00" }
        let f = DateFormatter()
        f.dateFormat = "h a"
        let startLabel = f.string(from: date)
        let endHour = (h + 1) % 24
        comps.hour = endHour
        guard let endDate = cal.date(from: comps) else { return startLabel }
        let endLabel = f.string(from: endDate)
        return "\(startLabel) – \(endLabel)"
    }

    // MARK: - Save / lookup

    private func computeHourStart() -> Date? {
        let cal = Calendar.current
        return cal.date(bySettingHour: hour, minute: 0, second: 0, of: day)
    }

    private func refreshExistingNotice() {
        guard let hourStart = computeHourStart() else {
            existingEntryNotice = nil
            return
        }
        let hourEnd = hourStart.addingTimeInterval(3600)
        Task { @MainActor in
            do {
                let existing = try await repository.fetch(in: hourStart..<hourEnd)
                if let prior = existing.first {
                    let label = prior.description.isEmpty ? "(no description)" : prior.description
                    self.existingEntryNotice = "Will replace existing entry: \(label)"
                } else {
                    self.existingEntryNotice = nil
                }
            } catch {
                self.existingEntryNotice = nil
            }
        }
    }

    private func save() {
        guard let hourStart = computeHourStart() else {
            status = .failed("Couldn't compute hour start.")
            return
        }
        let trimmedDescription = description.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedDescription.isEmpty else { return }
        status = .saving
        Task { @MainActor in
            do {
                try await self.persistEntry(
                    hourStart: hourStart,
                    description: trimmedDescription,
                    billable: billable
                )
                onSaved()
                dismiss()
            } catch {
                status = .failed("Save failed: \(error)")
            }
        }
    }

    /// Upsert at the chosen hour: if an entry exists, update in place
    /// (preserving its id + Harvest export state). Otherwise create a new
    /// confirmed user-typed entry.
    private func persistEntry(
        hourStart: Date,
        description: String,
        billable: Bool
    ) async throws {
        let hourEnd = hourStart.addingTimeInterval(3600)
        let now = Date()
        let existing = try await repository.fetch(in: hourStart..<hourEnd)
        if var prior = existing.first {
            prior.description = description
            prior.status = .edited
            prior.billable = billable
            prior.updatedAt = now
            try await repository.upsert(prior)
        } else {
            let entry = TimeEntry(
                id: UUID(),
                hourStart: hourStart,
                hourEnd: hourEnd,
                description: description,
                status: .confirmed,
                source: .userTyped,
                billable: billable,
                projectRef: nil,
                createdAt: now,
                updatedAt: now
            )
            try await repository.upsert(entry)
        }
    }
}
