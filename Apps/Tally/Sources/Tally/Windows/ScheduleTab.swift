import SwiftUI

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
            Section("Check-ins") {
                Picker("Cadence", selection: $settings.settings.checkInCadence) {
                    Text("Every hour").tag(AppSettings.CheckInCadence.everyHour)
                    Text("Every 30 minutes").tag(AppSettings.CheckInCadence.every30Min)
                    Text("Custom").tag(AppSettings.CheckInCadence.custom)
                }
                Picker("Catch-up after wake", selection: $settings.settings.catchupPolicy) {
                    Text("Ask").tag(AppSettings.CatchupPolicy.ask)
                    Text("Auto-draft").tag(AppSettings.CatchupPolicy.autoDraft)
                    Text("Skip").tag(AppSettings.CatchupPolicy.skip)
                }
            }
            Section("Morning brief") {
                Toggle("Enabled", isOn: $settings.settings.morningBriefEnabled)
                TimeOfDayField(label: "At", value: $settings.settings.morningBriefAt)
                    .disabled(!settings.settings.morningBriefEnabled)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(Palette.background)
    }
}

struct TimeOfDayField: View {
    let label: String
    @Binding var value: AppSettings.TimeOfDay

    var body: some View {
        HStack {
            Text(label)
            Spacer()
            DatePicker("", selection: bridge, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .frame(width: 100)
        }
    }

    private var bridge: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(
                    bySettingHour: value.hour,
                    minute: value.minute,
                    second: 0,
                    of: Date()
                ) ?? Date()
            },
            set: { newDate in
                let c = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                value = AppSettings.TimeOfDay(hour: c.hour ?? 0, minute: c.minute ?? 0)
            }
        )
    }
}
