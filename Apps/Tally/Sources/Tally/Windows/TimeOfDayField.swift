import SwiftUI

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
