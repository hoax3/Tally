import SwiftUI
import TallyKit

struct HUDPill: View {
    let suggestions: [Suggestion]
    var onConfirm: (Suggestion) -> Void
    var onSkip: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Circle().fill(Palette.accent).frame(width: 8, height: 8)
            Text("What were you doing?")
                .font(.system(size: 11))
                .foregroundStyle(Palette.body)
            ForEach(Array(suggestions.prefix(3).enumerated()), id: \.offset) { idx, s in
                Button(action: { onConfirm(s) }) {
                    Text(s.text)
                        .font(.system(size: 10))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(idx == 0 ? Palette.accent.opacity(0.25) : Color.white.opacity(0.08))
                        .foregroundStyle(idx == 0 ? Palette.accent : Palette.body)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            Button(action: onSkip) {
                Text("Skip")
                    .font(.system(size: 10))
                    .foregroundStyle(Palette.bodyDim)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Capsule().fill(Palette.panel.opacity(0.95)))
        .overlay(Capsule().stroke(Color.white.opacity(0.08), lineWidth: 1))
        .shadow(color: .black.opacity(0.4), radius: 12, y: 8)
    }
}
