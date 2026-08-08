import SwiftUI

/// Mon–Sun billable-hour bars for the Stitch Weekly Summary card.
struct WeeklySummaryChart: View {
    let bars: [HistoryViewModel.WeekDayBar]
    let averageHours: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .lastTextBaseline) {
                Text("Weekly Summary")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Palette.body)
                Spacer()
                if let averageHours {
                    Text(String(format: "Avg. %.1fh/day", averageHours))
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Palette.bodyDim)
                } else {
                    Text("No billable hours yet")
                        .font(.system(size: 11))
                        .foregroundStyle(Palette.bodyFaint)
                }
            }

            HStack(alignment: .bottom, spacing: 10) {
                ForEach(bars) { bar in
                    VStack(spacing: 8) {
                        GeometryReader { geo in
                            let height = barHeight(for: bar.hours, in: geo.size.height)
                            VStack {
                                Spacer(minLength: 0)
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(fill(for: bar))
                                    .frame(height: max(height, bar.hours > 0 ? 4 : 2))
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(Color.white.opacity(0.04))
                            )
                        }
                        Text(bar.label)
                            .font(.system(size: 11, weight: bar.isToday ? .bold : .medium, design: .monospaced))
                            .foregroundStyle(bar.isToday ? Palette.accent : Palette.bodyDim)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 140)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Palette.panel)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.white.opacity(0.05), lineWidth: 1)
                )
        )
    }

    private var maxHours: Double {
        max(bars.map(\.hours).max() ?? 0, 1)
    }

    private func barHeight(for hours: Double, in available: CGFloat) -> CGFloat {
        guard hours > 0 else { return 2 }
        return available * CGFloat(hours / maxHours)
    }

    private func fill(for bar: HistoryViewModel.WeekDayBar) -> Color {
        if bar.isToday {
            return Palette.accent
        }
        if bar.hours <= 0 {
            return Palette.accent.opacity(0.08)
        }
        let ratio = bar.hours / maxHours
        return Palette.accent.opacity(0.2 + 0.45 * ratio)
    }
}
