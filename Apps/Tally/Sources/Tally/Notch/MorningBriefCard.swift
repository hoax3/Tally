import SwiftUI
import TallyKit

/// One-shot morning summary panel. Shown by MorningBriefRunner once per
/// workday after the configured brief time. Composable: any of agenda /
/// yesterday / focus blocks can be present or absent; the card lays out
/// only the ones with content.
struct MorningBriefCard: View {
    let model: MorningBriefModel
    var onOpenHistory: () -> Void
    var onDismiss: () -> Void

    let notchWidth: CGFloat
    let notchHeight: CGFloat
    let shoulderInset: CGFloat

    @State private var expanded: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header

            if model.isEmpty {
                emptyState
            } else {
                if let agenda = model.agenda {
                    agendaSection(agenda)
                }
                if let yesterday = model.yesterday {
                    yesterdaySection(yesterday)
                }
                if let focus = model.focus {
                    focusSection(focus)
                }
            }

            footer
                .padding(.top, 2)
        }
        .padding(.horizontal, 22)
        .padding(.top, notchHeight + 14)
        .padding(.bottom, 12)
        .frame(width: notchWidth + shoulderInset * 2)
        .background(
            NotchWrappingShape(
                notchWidth: notchWidth,
                notchHeight: notchHeight,
                notchCornerRadius: 10,
                bottomCornerRadius: 22,
                topCornerRadius: 22
            )
            .fill(Color.black)
        )
        .contentShape(
            NotchWrappingShape(
                notchWidth: notchWidth,
                notchHeight: notchHeight,
                notchCornerRadius: 10,
                bottomCornerRadius: 22,
                topCornerRadius: 14
            )
        )
        .overlay(shortcutOverlay)
        .scaleEffect(
            x: expanded ? 1.0 : 0.55,
            y: expanded ? 1.0 : 0.12,
            anchor: .top
        )
        .opacity(expanded ? 1.0 : 0.0)
        .onAppear {
            DispatchQueue.main.async {
                withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
                    expanded = true
                }
            }
        }
    }

    // MARK: Header / footer / empty

    private var header: some View {
        HStack {
            Text("TALLY · MORNING BRIEF")
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(Palette.bodyFaint)
            Spacer()
            Text(model.dayLabel.uppercased())
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(Palette.bodyFaint)
        }
    }

    private var footer: some View {
        HStack(spacing: 6) {
            Button { onOpenHistory() } label: {
                Label("Open History", systemImage: "list.bullet.rectangle")
                    .font(.system(size: 11))
            }
            .buttonStyle(.borderless)
            .tint(Palette.accent)
            Spacer()
            Text("esc dismiss")
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(Palette.bodyFaint)
        }
    }

    private var emptyState: some View {
        Text("Nothing to brief — quiet morning ahead.")
            .font(.system(size: 11))
            .foregroundStyle(Palette.bodyDim)
    }

    // MARK: Block sections

    @ViewBuilder
    private func agendaSection(_ block: MorningBriefModel.AgendaBlock) -> some View {
        sectionLabel("TODAY'S AGENDA")
        VStack(alignment: .leading, spacing: 3) {
            ForEach(block.items) { item in
                HStack(spacing: 8) {
                    Text(timeLabel(for: item.start))
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(Palette.bodyFaint)
                        .frame(width: 48, alignment: .leading)
                    Text(item.title)
                        .font(.system(size: 11))
                        .foregroundStyle(Palette.body)
                        .lineLimit(1)
                    Spacer()
                }
            }
        }
    }

    @ViewBuilder
    private func yesterdaySection(_ block: MorningBriefModel.YesterdayBlock) -> some View {
        sectionLabel("YESTERDAY")
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(formatHours(block.totalHours))
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Palette.body)
            VStack(alignment: .leading, spacing: 1) {
                Text("logged")
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.bodyDim)
                Text(yesterdaySubtitle(block))
                    .font(.system(size: 10))
                    .foregroundStyle(Palette.bodyFaint)
            }
            Spacer()
        }
        if !block.topEntries.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                ForEach(block.topEntries) { entry in
                    HStack(spacing: 8) {
                        Text(timeLabel(for: entry.hourStart))
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(Palette.bodyFaint)
                            .frame(width: 48, alignment: .leading)
                        Text(entry.description.isEmpty ? "(no description)" : entry.description)
                            .font(.system(size: 11))
                            .foregroundStyle(Palette.body)
                            .lineLimit(1)
                        Spacer()
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func focusSection(_ block: MorningBriefModel.FocusBlock) -> some View {
        sectionLabel("SUGGESTED FOCUS")
        VStack(alignment: .leading, spacing: 3) {
            ForEach(Array(block.bullets.enumerated()), id: \.offset) { _, bullet in
                HStack(alignment: .top, spacing: 8) {
                    Text("·")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Palette.bodyFaint)
                        .frame(width: 12, alignment: .leading)
                    Text(bullet)
                        .font(.system(size: 11))
                        .foregroundStyle(Palette.body)
                        .lineLimit(2)
                    Spacer()
                }
            }
        }
    }

    // MARK: Helpers

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 9, design: .monospaced))
            .foregroundStyle(Palette.bodyFaint)
    }

    private func yesterdaySubtitle(_ block: MorningBriefModel.YesterdayBlock) -> String {
        if block.confirmedCount == 0 && block.skippedCount == 0 {
            return "Nothing recorded"
        }
        var parts: [String] = []
        if block.confirmedCount > 0 { parts.append("\(block.confirmedCount) confirmed") }
        if block.skippedCount > 0 { parts.append("\(block.skippedCount) skipped") }
        return parts.joined(separator: " · ")
    }

    private var shortcutOverlay: some View {
        ZStack {
            Button("") { onDismiss() }
                .keyboardShortcut(.escape, modifiers: [])
            Button("") { onOpenHistory() }
                .keyboardShortcut(.return, modifiers: [])
        }
        .opacity(0)
        .allowsHitTesting(false)
    }

    private func formatHours(_ hours: Double) -> String {
        if hours == 0 { return "0h" }
        if hours == floor(hours) { return "\(Int(hours))h" }
        return String(format: "%.1fh", hours)
    }

    private func timeLabel(for date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return f.string(from: date)
    }
}
