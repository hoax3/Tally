import Foundation
import TallyKit

public enum PromptStyle: Sendable {
    case terse
    case descriptive
    case verbatim
}

public enum PromptBuilder {
    public static func build(
        window: ContextWindow,
        count: Int,
        style: PromptStyle,
        includeWindowTitles: Bool = false,
        includeCalendarTitles: Bool = true
    ) -> LLMRequest {
        let hourRange = formatHourRange(start: window.hourStart, end: window.hourEnd)

        let topApps = window.appBreakdown
            .prefix(5)
            .map { "\($0.app), \($0.count) min" }
            .joined(separator: ", ")

        let titles: String = includeWindowTitles
            ? window.snapshots
                .compactMap { $0.windowTitle }
                .reduce(into: [String: Int]()) { acc, title in acc[title, default: 0] += 1 }
                .sorted { $0.value > $1.value }
                .prefix(5)
                .map { "\"\($0.key)\", \($0.value)x" }
                .joined(separator: ", ")
            : ""

        let events: String = includeCalendarTitles
            ? window.calendarEvents
                .map { "\"\($0.title)\"" }
                .joined(separator: ", ")
            : ""

        let styleHint: String = switch style {
            case .terse:        "Each suggestion should be 4-8 words. No filler."
            case .descriptive:  "Each suggestion should be 8-15 words and convey what was accomplished."
            case .verbatim:     "Echo the dominant signal directly — minimal paraphrasing."
        }

        let systemPrompt = """
        You are a billing-hours assistant. Given a user's recent computer activity for one hour, propose \(count) plausible descriptions of what they were working on. Output STRICT JSON: an array of \(count) strings. No prose, no markdown, just the JSON array.

        \(styleHint)
        """

        var userPromptParts: [String] = []
        userPromptParts.append("Hour: \(hourRange)")
        if !topApps.isEmpty {
            userPromptParts.append("Top apps this hour: \(topApps)")
        }
        if !titles.isEmpty {
            userPromptParts.append("Top window titles: \(titles)")
        }
        if !events.isEmpty {
            userPromptParts.append("Calendar events overlapping: \(events)")
        }

        return LLMRequest(
            systemPrompt: systemPrompt,
            userPrompt: userPromptParts.joined(separator: "\n"),
            maxOutputTokens: 256,
            temperature: 0.5
        )
    }

    /// Human-readable hour range matching the notch UI (avoids ISO8601 + parenthetical patterns that break Foundation Models).
    static func formatHourRange(start: Date, end: Date) -> String {
        let timeFormatter = DateFormatter()
        timeFormatter.timeZone = TimeZone.current
        timeFormatter.dateFormat = "h:mm"
        let suffixFormatter = DateFormatter()
        suffixFormatter.timeZone = TimeZone.current
        suffixFormatter.dateFormat = "a"
        return "\(timeFormatter.string(from: start)) – \(timeFormatter.string(from: end)) \(suffixFormatter.string(from: end))"
    }
}
