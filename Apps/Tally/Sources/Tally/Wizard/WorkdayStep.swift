import SwiftUI

struct WorkdayStep: View {
    @Bindable var settings: SettingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Workday")
                .font(.title2)
                .foregroundStyle(Palette.body)
            Text("When should Tally check in? Defaults are sensible — change later in Settings.")
                .foregroundStyle(Palette.bodyDim)
                .font(.callout)

            HStack {
                TimeOfDayField(label: "Start", value: $settings.settings.workdayStart)
                TimeOfDayField(label: "End", value: $settings.settings.workdayEnd)
            }

            Picker("Cadence", selection: $settings.settings.checkInCadence) {
                Text("Every hour").tag(AppSettings.CheckInCadence.everyHour)
                Text("Every 30 minutes").tag(AppSettings.CheckInCadence.every30Min)
            }
            .pickerStyle(.segmented)
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
