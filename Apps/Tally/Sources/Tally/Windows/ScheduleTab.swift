import SwiftUI
import TallyKit

struct ScheduleTab: View {
    @Bindable var settings: SettingsStore

    private let weekdayLabels: [(Int, String)] = [
        (2, "Mon"), (3, "Tue"), (4, "Wed"), (5, "Thu"), (6, "Fri"), (7, "Sat"), (1, "Sun"),
    ]

    var body: some View {
        Form {
            Section("Workday") {
                HStack(spacing: 6) {
                    ForEach(weekdayLabels, id: \.0) { value, label in
                        let isOn = settings.settings.workdayWeekdays.contains(value)
                        Button(label) {
                            if isOn { settings.settings.workdayWeekdays.remove(value) }
                            else { settings.settings.workdayWeekdays.insert(value) }
                        }
                        .buttonStyle(.bordered)
                        .tint(isOn ? Palette.accent : Palette.bodyDim)
                    }
                }
                TimeOfDayField(label: "Start", value: $settings.settings.workdayStart)
                TimeOfDayField(label: "End",   value: $settings.settings.workdayEnd)
            }
            Section("Lunch break") {
                Toggle("Suppress check-ins during lunch", isOn: lunchEnabled)
                if lunchEnabled.wrappedValue {
                    TimeOfDayField(label: "From", value: lunchStartBinding)
                    TimeOfDayField(label: "To",   value: lunchEndBinding)
                }
            }
            Section("Check-ins") {
                Picker("Cadence", selection: $settings.settings.checkInCadence) {
                    Text("Every hour").tag(AppSettings.CheckInCadence.everyHour)
                    Text("Every 30 minutes").tag(AppSettings.CheckInCadence.every30Min)
                    Text("Custom interval").tag(AppSettings.CheckInCadence.custom)
                }
                .help("How often Tally asks what you were doing during the workday.")
                if settings.settings.checkInCadence == .custom {
                    Stepper(
                        "Every \(settings.settings.customIntervalMinutes) minutes",
                        value: $settings.settings.customIntervalMinutes,
                        in: 15...180,
                        step: 15
                    )
                }
                Picker("Catch-up after wake", selection: $settings.settings.catchupPolicy) {
                    Text("Ask").tag(AppSettings.CatchupPolicy.ask)
                    Text("Auto-draft").tag(AppSettings.CatchupPolicy.autoDraft)
                    Text("Skip").tag(AppSettings.CatchupPolicy.skip)
                }
                .help("What to do when your Mac was asleep and hours were missed.")
            }
            Section("Quiet windows") {
                ForEach($settings.settings.quietWindows) { $window in
                    HStack {
                        TimeOfDayField(label: "From", value: $window.start)
                        TimeOfDayField(label: "To", value: $window.end)
                    }
                }
                Button("Add quiet window") {
                    settings.settings.quietWindows.append(
                        .init(start: .init(hour: 15, minute: 0), end: .init(hour: 16, minute: 0))
                    )
                }
                .help("Blocks of time where check-ins never fire (meetings, focus blocks, etc.).")
                .disabled(settings.settings.quietWindows.count >= 5)
                if !settings.settings.quietWindows.isEmpty {
                    Button("Clear all quiet windows", role: .destructive) {
                        settings.settings.quietWindows.removeAll()
                    }
                }
            }
            Section("Morning brief") {
                Toggle("Enabled", isOn: $settings.settings.morningBriefEnabled)
                TimeOfDayField(label: "At", value: $settings.settings.morningBriefAt)
                    .disabled(!settings.settings.morningBriefEnabled)
                if settings.settings.morningBriefEnabled {
                    Text("Composition")
                        .font(.caption)
                        .foregroundStyle(Palette.bodyDim)
                    ForEach(MorningBriefBlock.allCases) { block in
                        Toggle(
                            block.displayName,
                            isOn: Binding(
                                get: { settings.settings.morningBriefBlocks.contains(block) },
                                set: { isOn in
                                    if isOn {
                                        settings.settings.morningBriefBlocks.insert(block)
                                    } else {
                                        settings.settings.morningBriefBlocks.remove(block)
                                    }
                                }
                            )
                        )
                    }
                }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(Palette.background)
    }

    private var lunchEnabled: Binding<Bool> {
        Binding(
            get: { settings.settings.lunchStart != nil },
            set: { enabled in
                if enabled {
                    settings.settings.lunchStart = settings.settings.lunchStart ?? .init(hour: 12, minute: 0)
                    settings.settings.lunchEnd = settings.settings.lunchEnd ?? .init(hour: 13, minute: 0)
                } else {
                    settings.settings.lunchStart = nil
                    settings.settings.lunchEnd = nil
                }
            }
        )
    }

    private var lunchStartBinding: Binding<AppSettings.TimeOfDay> {
        Binding(
            get: { settings.settings.lunchStart ?? .init(hour: 12, minute: 0) },
            set: { settings.settings.lunchStart = $0 }
        )
    }

    private var lunchEndBinding: Binding<AppSettings.TimeOfDay> {
        Binding(
            get: { settings.settings.lunchEnd ?? .init(hour: 13, minute: 0) },
            set: { settings.settings.lunchEnd = $0 }
        )
    }
}
