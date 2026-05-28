import Foundation
import TallyKit
import TallyStore
import SuggestionEngine
import ContextObservers

/// Stateless coordinator that assembles a `MorningBriefModel` from up to three
/// independent block builders (agenda / yesterday / focus). Each block can
/// fail or no-op without affecting the others — a dead LLM should not break
/// the brief, an empty calendar should not block yesterday-in-numbers.
struct MorningBriefComposer {
    let repository: TimeEntryRepository
    let calendarObserver: CalendarObserver?
    let suggestionEngine: SuggestionEngine?

    /// Compose the brief for `referenceDay` (today). Looks back to the most
    /// recent prior workday for yesterday stats; agenda items come from
    /// today's calendar.
    func compose(
        referenceDay: Date,
        blocks: Set<MorningBriefBlock>,
        workdayWeekdays: Set<Int>,
        calendar: Calendar = .current
    ) async -> MorningBriefModel {
        let labelFmt = DateFormatter()
        labelFmt.calendar = calendar
        labelFmt.timeZone = calendar.timeZone
        labelFmt.dateFormat = "EEEE, MMM d"
        let dayLabel = labelFmt.string(from: referenceDay)

        let agenda: MorningBriefModel.AgendaBlock? = blocks.contains(.agenda)
            ? buildAgenda(day: referenceDay, calendar: calendar)
            : nil

        let yesterday: MorningBriefModel.YesterdayBlock? = blocks.contains(.yesterday)
            ? await buildYesterday(
                today: referenceDay,
                workdayWeekdays: workdayWeekdays,
                calendar: calendar
            )
            : nil

        // Focus depends on yesterday + agenda inputs, so runs after they
        // resolve. Skipped silently when the engine isn't available or the
        // call fails — we never block the brief on the LLM.
        let focus: MorningBriefModel.FocusBlock? = await {
            guard blocks.contains(.focus), let engine = suggestionEngine else { return nil }
            return await buildFocus(
                yesterdayEntries: yesterday?.topEntries ?? [],
                agenda: agenda?.items ?? [],
                engine: engine
            )
        }()

        return MorningBriefModel(
            dayLabel: dayLabel,
            agenda: agenda,
            yesterday: yesterday,
            focus: focus
        )
    }

    // MARK: Block builders

    /// Today's agenda from EventKit. Returns nil when the calendar observer is
    /// unavailable, unauthorized, or has zero events on the day — letting the
    /// presenter hide the block entirely instead of rendering an empty header.
    private func buildAgenda(
        day: Date,
        calendar: Calendar
    ) -> MorningBriefModel.AgendaBlock? {
        guard let calendarObserver else { return nil }
        let dayStart = calendar.startOfDay(for: day)
        guard let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else { return nil }
        let events = calendarObserver.events(in: dayStart..<dayEnd)
        let items = events
            .filter { !$0.title.isEmpty }
            .sorted { $0.start < $1.start }
            .prefix(8)
            .map {
                MorningBriefModel.AgendaItem(
                    id: $0.id, title: $0.title, start: $0.start, end: $0.end
                )
            }
        if items.isEmpty { return nil }
        return .init(items: Array(items))
    }

    /// Yesterday's confirmed/skipped entries summarized. `lastWorkdayBefore`
    /// jumps over weekends so Monday's brief still reports Friday.
    private func buildYesterday(
        today: Date,
        workdayWeekdays: Set<Int>,
        calendar: Calendar
    ) async -> MorningBriefModel.YesterdayBlock? {
        let lookback = MorningBriefRunner.lastWorkdayBefore(today, weekdays: workdayWeekdays, calendar: calendar)
        guard let nextDay = calendar.date(byAdding: .day, value: 1, to: lookback) else { return nil }
        let entries = (try? await repository.fetch(in: lookback..<nextDay)) ?? []
        let confirmed = entries.filter { $0.status == .confirmed }
        let skipped = entries.filter { $0.status == .skipped }.count
        let totalHours = confirmed.reduce(0.0) { acc, e in
            acc + e.hourEnd.timeIntervalSince(e.hourStart) / 3600.0
        }
        if confirmed.isEmpty && skipped == 0 { return nil }
        return .init(
            totalHours: totalHours,
            confirmedCount: confirmed.count,
            skippedCount: skipped,
            topEntries: Array(confirmed.prefix(4))
        )
    }

    /// Suggested-focus bullets. Returns nil if the LLM call fails, returns
    /// non-JSON, or returns zero bullets — never throws.
    private func buildFocus(
        yesterdayEntries: [TimeEntry],
        agenda: [MorningBriefModel.AgendaItem],
        engine: SuggestionEngine
    ) async -> MorningBriefModel.FocusBlock? {
        let request = MorningBriefFocusPrompt.build(
            yesterdayEntries: yesterdayEntries,
            todaysAgenda: agenda,
            bulletCount: 3
        )
        do {
            let (text, providerID) = try await engine.completeRaw(request: request)
            let cleaned = stripCodeFences(text.trimmingCharacters(in: .whitespacesAndNewlines))
            guard let data = cleaned.data(using: .utf8),
                  let parsed = try? JSONDecoder().decode([String].self, from: data)
            else { return nil }
            let bullets = parsed
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            guard !bullets.isEmpty else { return nil }
            return .init(bullets: Array(bullets.prefix(3)), providerID: providerID)
        } catch {
            return nil
        }
    }

    /// Mirrors `SuggestionEngine.stripCodeFences` — local LLMs sometimes wrap
    /// JSON in ``` fences even when told not to. Pulled here rather than
    /// exposed publicly to keep the engine API small.
    private func stripCodeFences(_ s: String) -> String {
        var trimmed = s
        if trimmed.hasPrefix("```") {
            if let firstNewline = trimmed.firstIndex(of: "\n") {
                trimmed = String(trimmed[trimmed.index(after: firstNewline)...])
            }
        }
        if trimmed.hasSuffix("```") {
            trimmed = String(trimmed.dropLast(3))
        }
        return trimmed.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
