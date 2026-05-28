import SwiftUI

/// Summary panel shown by the catch-up controller when multiple missed
/// hours are detected on launch / wake. Lets the user choose between
/// walking through each one, auto-drafting all via the LLM, or dismissing
/// for now (will re-prompt next launch / wake).
struct CatchupSummaryCard: View {
    let missedCount: Int
    let hourLabels: [String]   // first few hour labels, to give the user a feel
    /// When false, the auto-draft row is shown as a "Set up AI first →" hint
    /// that opens Settings → AI instead of running the auto-draft.
    let aiEnabled: Bool
    var onWalkThrough: () -> Void
    var onAutoDraft: () -> Void
    var onSetupAI: () -> Void
    var onLater: () -> Void

    let notchWidth: CGFloat
    let notchHeight: CGFloat
    let shoulderInset: CGFloat

    @State private var expanded: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("TALLY · CATCH-UP")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(Palette.bodyFaint)
                Spacer()
                Text("\(missedCount) missed")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(Palette.bodyFaint)
            }
            Text("You have \(missedCount) unrecorded hour\(missedCount == 1 ? "" : "s") today.")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Palette.body)
            if !hourLabels.isEmpty {
                Text(hourLabels.joined(separator: " · "))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Palette.bodyDim)
                    .lineLimit(2)
            }
            VStack(spacing: 4) {
                Button { onWalkThrough() } label: {
                    actionRow(icon: "list.bullet", title: "Walk through each", subtitle: "Confirm or edit one at a time", shortcut: "↵")
                }
                .buttonStyle(.plain)
                Button {
                    aiEnabled ? onAutoDraft() : onSetupAI()
                } label: {
                    actionRow(
                        icon: "sparkles",
                        title: "Auto-draft all",
                        subtitle: aiEnabled
                            ? "AI fills each from calendar + context"
                            : "Set up AI first →",
                        shortcut: "A",
                        dimmed: !aiEnabled
                    )
                }
                .buttonStyle(.plain)
                Button { onLater() } label: {
                    actionRow(icon: "clock.arrow.circlepath", title: "Later", subtitle: "Ask again next launch", shortcut: "L")
                }
                .buttonStyle(.plain)
            }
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

    private var shortcutOverlay: some View {
        ZStack {
            Button("") { onWalkThrough() }
                .keyboardShortcut(.return, modifiers: [])
            Button("") {
                aiEnabled ? onAutoDraft() : onSetupAI()
            }
            .keyboardShortcut(KeyEquivalent("a"), modifiers: [])
            Button("") { onLater() }
                .keyboardShortcut(KeyEquivalent("l"), modifiers: [])
            Button("") { onLater() }
                .keyboardShortcut(.escape, modifiers: [])
        }
        .opacity(0)
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func actionRow(
        icon: String,
        title: String,
        subtitle: String,
        shortcut: String,
        dimmed: Bool = false
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 12))
                .foregroundStyle(dimmed ? Palette.bodyDim : Palette.accent)
                .frame(width: 18)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(dimmed ? Palette.bodyDim : Palette.body)
                Text(subtitle)
                    .font(.system(size: 10))
                    .foregroundStyle(dimmed ? Palette.accent.opacity(0.7) : Palette.bodyDim)
            }
            Spacer()
            Text(shortcut)
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(Palette.bodyFaint)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.white.opacity(0.08))
                .cornerRadius(3)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.white.opacity(dimmed ? 0.02 : 0.04))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.white.opacity(dimmed ? 0.04 : 0.06), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .contentShape(Rectangle())
    }
}
