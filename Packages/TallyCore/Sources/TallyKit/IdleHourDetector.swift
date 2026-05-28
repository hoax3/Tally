import Foundation

/// Heuristic for "user was away" hours — skip LLM to save cost and friction.
public enum IdleHourDetector {
    /// True when there are no overlapping calendar events and activity signals are flat.
    public static func isIdle(window: ContextWindow) -> Bool {
        guard window.calendarEvents.isEmpty else { return false }
        let snapshots = window.snapshots
        guard !snapshots.isEmpty else { return true }

        let distinctApps = Set(snapshots.map(\.frontApp))
        if distinctApps.count >= 2 { return false }

        let titles = snapshots.compactMap(\.windowTitle).filter { !$0.isEmpty }
        if titles.isEmpty { return true }
        return Set(titles).count <= 1
    }
}
