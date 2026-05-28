import Foundation
import Scheduler

enum WorkdayConfig {
    static func window(from settings: AppSettings) -> WorkdayWindow {
        let start = WorkdayWindow.TimeOfDay(
            hour: settings.workdayStart.hour,
            minute: settings.workdayStart.minute
        )
        let end = WorkdayWindow.TimeOfDay(
            hour: settings.workdayEnd.hour,
            minute: settings.workdayEnd.minute
        )
        let lunch: WorkdayWindow.Range? = {
            guard let ls = settings.lunchStart, let le = settings.lunchEnd else { return nil }
            return WorkdayWindow.Range(
                start: .init(hour: ls.hour, minute: ls.minute),
                end: .init(hour: le.hour, minute: le.minute)
            )
        }()
        let quietRanges = settings.quietWindows.map {
            WorkdayWindow.Range(
                start: .init(hour: $0.start.hour, minute: $0.start.minute),
                end: .init(hour: $0.end.hour, minute: $0.end.minute)
            )
        }
        return WorkdayWindow(
            weekdays: settings.workdayWeekdays,
            dayRange: .init(start: start, end: end),
            lunch: lunch,
            quietRanges: quietRanges
        )
    }

    static func cadence(from settings: AppSettings) -> CheckInCadence {
        switch settings.checkInCadence {
        case .everyHour: return .everyHour
        case .every30Min: return .everyHalfHour
        case .custom:
            return .custom(TimeInterval(max(15, settings.customIntervalMinutes) * 60))
        }
    }
}
