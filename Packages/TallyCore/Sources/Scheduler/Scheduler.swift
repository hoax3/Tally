import Foundation
import TallyKit

public final class Scheduler: @unchecked Sendable {
    public typealias FireHandler = @Sendable (Date) async -> Void

    /// Seconds before `onFire` to invoke `onPrefetch` with the upcoming check-in instant.
    public static let prefetchLeadTime: TimeInterval = 120

    private let window: WorkdayWindow
    private let cadence: CheckInCadence
    private let clock: any Clock
    private let calendar: Calendar
    private let onFire: FireHandler
    private let onPrefetch: FireHandler?

    private let lock = NSLock()
    private var task: Task<Void, Never>?

    public init(
        window: WorkdayWindow,
        cadence: CheckInCadence,
        clock: any Clock = SystemClock(),
        calendar: Calendar = .current,
        onPrefetch: FireHandler? = nil,
        onFire: @escaping FireHandler
    ) {
        self.window = window
        self.cadence = cadence
        self.clock = clock
        self.calendar = calendar
        self.onPrefetch = onPrefetch
        self.onFire = onFire
    }

    public func start() {
        stop()
        lock.withLock {
            task = Task { [weak self] in
                await self?.runLoop()
            }
        }
    }

    public func stop() {
        lock.withLock {
            task?.cancel()
            task = nil
        }
    }

    /// Synchronously compute the next planned fire time from `now`. Exposed for tests
    /// and for callers that want to surface the upcoming check-in in the UI.
    public func nextFireTime(after now: Date) -> Date? {
        window.nextFireTime(after: now, cadence: cadence, calendar: calendar)
    }

    /// Manually trigger a single onFire callback. Useful for catch-up flows and tests.
    public func fire(at instant: Date) async {
        await onFire(instant)
    }

    private func runLoop() async {
        while !Task.isCancelled {
            let now = clock.now()
            guard let nextFire = window.nextFireTime(after: now, cadence: cadence, calendar: calendar) else {
                try? await Task.sleep(for: .seconds(3600))
                continue
            }

            if let onPrefetch {
                let prefetchAt = nextFire.addingTimeInterval(-Self.prefetchLeadTime)
                if prefetchAt > now {
                    let prefetchDelay = prefetchAt.timeIntervalSince(now)
                    try? await Task.sleep(for: .seconds(prefetchDelay))
                    if Task.isCancelled { return }
                    await onPrefetch(nextFire)
                }
            }

            let fireDelay = nextFire.timeIntervalSince(clock.now())
            if fireDelay > 0 {
                try? await Task.sleep(for: .seconds(fireDelay))
            }
            if Task.isCancelled { return }
            await onFire(nextFire)
        }
    }
}
