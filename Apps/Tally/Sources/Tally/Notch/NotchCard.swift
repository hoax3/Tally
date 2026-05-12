import SwiftUI
import TallyKit

struct NotchCard: View {
    let hourLabel: String
    let suggestions: [Suggestion]
    var onConfirm: (Suggestion) -> Void
    var onEdit: () -> Void
    var onSkip: () -> Void

    @State private var freeText: String = ""

    private var hasSuggestions: Bool { !suggestions.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("TALLY · HOUR LOG")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(Palette.bodyFaint)
                Spacer()
                Text(hourLabel)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(Palette.bodyFaint)
            }
            Text("What were you doing?")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Palette.body)

            if hasSuggestions {
                VStack(spacing: 4) {
                    ForEach(Array(suggestions.prefix(3).enumerated()), id: \.offset) { idx, s in
                        suggestionRow(idx: idx, suggestion: s)
                    }
                }
                HStack {
                    Text("↵ confirm · E edit · S skip")
                    Spacer()
                    Text("\(suggestions.count)/\(suggestions.count)")
                }
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(Palette.bodyFaint)
                .padding(.top, 4)
            } else {
                freeTextField
                HStack {
                    Text("↵ save · S skip")
                    Spacer()
                    Text("no suggestions")
                }
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(Palette.bodyFaint)
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .frame(width: 380)
        .background(
            UnevenRoundedRectangle(
                cornerRadii: .init(topLeading: 0, bottomLeading: 28, bottomTrailing: 28, topTrailing: 0)
            )
            .fill(Color.black)
        )
        .overlay(shortcutOverlay)
    }

    private var freeTextField: some View {
        TextField("Type what you worked on…", text: $freeText)
            .textFieldStyle(.plain)
            .font(.system(size: 12))
            .foregroundStyle(Palette.body)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.05))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .onSubmit { submitFreeText() }
    }

    private func submitFreeText() {
        let trimmed = freeText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        onConfirm(
            Suggestion(text: trimmed, rank: 1, providerID: "user-typed", rationale: nil)
        )
    }

    private var shortcutOverlay: some View {
        ZStack {
            if hasSuggestions {
                Button("") { if let s = suggestions.first { onConfirm(s) } }
                    .keyboardShortcut(.return, modifiers: [])
                Button("") { if let s = suggestions.first { onConfirm(s) } }
                    .keyboardShortcut(KeyEquivalent("1"), modifiers: [])
                Button("") {
                    if suggestions.count > 1 { onConfirm(suggestions[1]) }
                }
                .keyboardShortcut(KeyEquivalent("2"), modifiers: [])
                Button("") {
                    if suggestions.count > 2 { onConfirm(suggestions[2]) }
                }
                .keyboardShortcut(KeyEquivalent("3"), modifiers: [])
                Button("") { onEdit() }
                    .keyboardShortcut(KeyEquivalent("e"), modifiers: [])
            } else {
                Button("") { submitFreeText() }
                    .keyboardShortcut(.return, modifiers: [])
            }
            Button("") { onSkip() }
                .keyboardShortcut(KeyEquivalent("s"), modifiers: [])
        }
        .opacity(0)
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func suggestionRow(idx: Int, suggestion: Suggestion) -> some View {
        let isPrimary = idx == 0
        HStack(spacing: 8) {
            Text("\(idx + 1)")
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(isPrimary ? Palette.accent : Palette.bodyFaint)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(isPrimary ? Palette.accent.opacity(0.18) : Color.white.opacity(0.08))
                .cornerRadius(3)
            Text(suggestion.text)
                .font(.system(size: 11))
                .foregroundStyle(Palette.body)
                .lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(isPrimary ? Palette.accent.opacity(0.10) : Color.white.opacity(0.04))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(isPrimary ? Palette.accent.opacity(0.4) : Color.white.opacity(0.06), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}
