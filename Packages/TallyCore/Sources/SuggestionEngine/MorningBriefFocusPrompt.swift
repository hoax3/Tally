import Foundation
import TallyKit

/// Builds the LLM request for the morning brief's "Suggested focus" block.
/// Inputs: yesterday's confirmed entries + today's agenda items.
/// Output target: 1–3 short bullets (≤12 words each), action-oriented.
public enum MorningBriefFocusPrompt {
    public static func build(
        yesterdayEntries: [TimeEntry],
        todaysAgenda: [MorningBriefModel.AgendaItem],
        bulletCount: Int = 3
    ) -> LLMRequest {
        let yesterdayLines = yesterdayEntries
            .prefix(10)
            .map { "- \($0.description.isEmpty ? "(blank)" : $0.description)" }
            .joined(separator: "\n")

        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        let agendaLines = todaysAgenda
            .prefix(8)
            .map { "- \(formatter.string(from: $0.start)) \($0.title)" }
            .joined(separator: "\n")

        let yesterdaySection = yesterdayLines.isEmpty
            ? "(none recorded)"
            : yesterdayLines
        let agendaSection = agendaLines.isEmpty
            ? "(empty calendar)"
            : agendaLines

        let systemPrompt = """
        You are a focused-day coach. Given what someone worked on yesterday and what's on their calendar today, suggest \(bulletCount) short, action-oriented focus bullets for today. Each bullet is ≤12 words. Output STRICT JSON: an array of \(bulletCount) strings. No prose, no markdown, just the JSON array.
        """

        let userPrompt = """
        Yesterday's entries:
        \(yesterdaySection)

        Today's calendar:
        \(agendaSection)
        """

        return LLMRequest(
            systemPrompt: systemPrompt,
            userPrompt: userPrompt,
            maxOutputTokens: 200,
            temperature: 0.4
        )
    }
}
