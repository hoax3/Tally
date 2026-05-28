import SwiftUI
import TallyKit

/// One-shot morning summary panel. Shown by MorningBriefRunner once per
/// workday after the configured brief time.
struct MorningBriefCard: View {
    let dayLabel: String
    let totalHours: Double
    let confirmedCount: Int
    let skippedCount: Int
    let topEntries: [TimeEntry]
    var onOpenHistory: () -> Void
    var onDismiss: () -> Void

    let notchWidth: CGFloat
    let notchHeight: CGFloat
    let shoulderInset: CGFloat

    @State private var expanded: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("TALLY · MORNING BRIEF")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(Palette.bodyFaint)
                Spacer()
                Text(dayLabel.uppercased())
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(Palette.bodyFaint)
            }

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(formatHours(totalHours))
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(Palette.body)
                VStack(alignment: .leading, spacing: 1) {
                    Text("logged yesterday")
                        .font(.system(size: 11))
                        .foregroundStyle(Palette.bodyDim)
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(Palette.bodyFaint)
                }
                Spacer()
            }

            if !topEntries.isEmpty {
                VStack(spacing: 3) {
                    ForEach(topEntries) { entry in
                        entryRow(entry: entry)
                    }
                }
            } else if confirmedCount == 0 {
                Text("No confirmed entries — yesterday is uncovered.")
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.bodyDim)
            }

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

    private var subtitle: String {
        if confirmedCount == 0 && skippedCount == 0 {
            return "Nothing recorded"
        }
        var parts: [String] = []
        if confirmedCount > 0 {
            parts.append("\(confirmedCount) confirmed")
        }
        if skippedCount > 0 {
            parts.append("\(skippedCount) skipped")
        }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder
    private func entryRow(entry: TimeEntry) -> some View {
        HStack(spacing: 8) {
            Text(timeLabel(for: entry))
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

    private func timeLabel(for entry: TimeEntry) -> String {
        let f = DateFormatter()
        f.dateFormat = "h a"
        return f.string(from: entry.hourStart)
    }
}
