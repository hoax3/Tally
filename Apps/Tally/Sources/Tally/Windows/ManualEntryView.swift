import SwiftUI
import TallyKit
import TallyStore

struct ManualEntryView: View {
    let repository: TimeEntryRepository
    var onSaved: () -> Void
    var onCancel: (() -> Void)?

    @State private var day: Date = Calendar.current.startOfDay(for: Date())
    @State private var hour: Int = Calendar.current.component(.hour, from: Date())
    @State private var description: String = ""
    @State private var billable: Bool = true
    @State private var status: SaveStatus = .idle
    @State private var existingEntryNotice: String?

    private enum SaveStatus: Equatable {
        case idle
        case saving
        case failed(String)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                fieldsCard
                footer
            }
            .padding(28)
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Palette.background)
        .preferredColorScheme(.dark)
        .onAppear {
            clampHourIfNeeded()
            refreshExistingNotice()
        }
        .onChange(of: day) { _, _ in
            clampHourIfNeeded()
            refreshExistingNotice()
        }
        .onChange(of: hour) { _, _ in refreshExistingNotice() }
    }

    // MARK: - Subviews

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Manual Entry")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Palette.body)
            Text("Log hours you forgot to capture — replaces any existing entry at the same hour.")
                .font(.system(size: 13))
                .foregroundStyle(Palette.bodyDim)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var fieldsCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            fieldRow(label: "Date") {
                DatePicker(
                    "",
                    selection: $day,
                    in: ...Date(),
                    displayedComponents: .date
                )
                .labelsHidden()
                .datePickerStyle(.field)
                .colorScheme(.dark)
            }

            fieldRow(label: "Hour") {
                Picker("", selection: $hour) {
                    ForEach(selectableHours, id: \.self) { h in
                        Text(hourLabel(h)).tag(h)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(maxWidth: 200, alignment: .trailing)
            }

            if let notice = existingEntryNotice {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "info.circle.fill")
                        .foregroundStyle(Palette.accent)
                    Text(notice)
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.bodyDim)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Palette.accent.opacity(0.1))
                )
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Description")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Palette.bodyDim)
                TextEditor(text: $description)
                    .font(.system(size: 14))
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .frame(minHeight: 160)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Palette.background)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )
            }

            fieldRow(label: "Billable") {
                Toggle("", isOn: $billable)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Palette.panel)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.white.opacity(0.05), lineWidth: 1)
                )
        )
    }

    private func fieldRow<Content: View>(
        label: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Palette.body)
            Spacer(minLength: 16)
            content()
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            if case .failed(let msg) = status {
                Text(msg)
                    .font(.system(size: 12))
                    .foregroundStyle(.red)
            }
            Spacer()
            if let onCancel {
                Button("Cancel") { onCancel() }
                    .keyboardShortcut(.escape, modifiers: [])
                    .buttonStyle(.plain)
                    .foregroundStyle(Palette.bodyDim)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
            }
            Button(action: save) {
                if case .saving = status {
                    ProgressView().controlSize(.small)
                } else {
                    Text("Save")
                        .font(.system(size: 13, weight: .semibold))
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(Palette.background)
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(canSave ? Palette.accent : Palette.accent.opacity(0.35))
            )
            .keyboardShortcut(.return, modifiers: .command)
            .disabled(!canSave)
        }
    }

    private var canSave: Bool {
        !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && status != .saving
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

    private func clampHourIfNeeded() {
        let allowed = selectableHours
        if !allowed.contains(hour), let last = allowed.last {
            hour = last
        }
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
