import Foundation
import AppKit
import TallyKit

public final class ActiveAppObserver: ContextObserver, @unchecked Sendable {
    public typealias CalendarLookup = @Sendable () async -> String?

    private let sink: any ContextSnapshotSink
    private let clock: any Clock
    private let windowReader: AccessibilityWindowReader
    private let calendarLookup: CalendarLookup
    private let interval: TimeInterval
    private var task: Task<Void, Never>?

    public init(
        sink: any ContextSnapshotSink,
        clock: any Clock = SystemClock(),
        windowReader: AccessibilityWindowReader = AccessibilityWindowReader(),
        calendarLookup: @escaping CalendarLookup = { nil },
        interval: TimeInterval = 60
    ) {
        self.sink = sink
        self.clock = clock
        self.windowReader = windowReader
        self.calendarLookup = calendarLookup
        self.interval = interval
    }

    public func start() async {
        task?.cancel()
        let interval = self.interval
        task = Task { [weak self] in
            while !Task.isCancelled {
                await self?.tick()
                try? await Task.sleep(for: .seconds(interval))
            }
        }
    }

    public func stop() async {
        task?.cancel()
        task = nil
    }

    private func tick() async {
        let info: (name: String, pid: pid_t)? = await MainActor.run {
            guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
            let name = app.localizedName ?? app.bundleIdentifier ?? "Unknown"
            return (name, app.processIdentifier)
        }
        guard let info else { return }
        let title = windowReader.isTrusted
            ? windowReader.titleForFrontmostWindow(ofProcess: info.pid)
            : nil
        let calendarID = await calendarLookup()
        let snapshot = Self.makeSnapshot(
            frontApp: info.name,
            windowTitle: title,
            calendarEventID: calendarID,
            clock: clock
        )
        await sink.append(snapshot)
    }

    public static func makeSnapshot(
        frontApp: String,
        windowTitle: String?,
        calendarEventID: String?,
        clock: any Clock
    ) -> ContextSnapshot {
        ContextSnapshot(
            capturedAt: clock.now(),
            frontApp: frontApp,
            windowTitle: windowTitle,
            calendarEventID: calendarEventID
        )
    }
}
