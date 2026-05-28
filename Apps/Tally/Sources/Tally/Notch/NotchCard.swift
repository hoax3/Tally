import SwiftUI
import TallyKit

struct NotchCard: View {
    let hourLabel: String
    @Bindable var state: CheckInPanelState
    var onConfirm: (Suggestion) -> Void
    var onSkip: () -> Void
    /// Saves top suggestion as draft (click-outside, 30s idle).
    var onDraft: (Suggestion?) -> Void = { _ in }
    /// Escape — close without persisting.
    var onEscape: () -> Void = {}
    /// Width of the hardware notch. The card draws shoulders on either side
    /// that extend up alongside the notch to the screen top.
    let notchWidth: CGFloat
    /// Height of the hardware notch (= safe-area top inset).
    let notchHeight: CGFloat
    /// Pixels of body that extend left/right past the notch — the shoulders.
    let shoulderInset: CGFloat

    @State private var freeText: String = ""
    @State private var selectedIndex: Int = 0
    @State private var expanded: Bool = false
    @State private var editing: Bool = false
    @State private var editText: String = ""
    /// When true, the edit field represents a brand-new user-typed entry
    /// (option 4 "Write your own…"), so commit persists it as `.userTyped`
    /// rather than as an edit of an existing suggestion.
    @State private var editingWriteOwn: Bool = false
    @State private var userInteracted: Bool = false
    @State private var autoDismissTask: Task<Void, Never>?

    private var isAway: Bool {
        if case .away = state.status { return true }
        return false
    }

    private var suggestions: [Suggestion] {
        if case .ready(let s) = state.status { return s }
        return []
    }
    private var isLoading: Bool {
        if case .loading = state.status { return true }
        return false
    }
    private var hasSuggestions: Bool { !suggestions.isEmpty }
    private var visibleCount: Int { min(suggestions.count, 3) }
    /// Number of selectable rows: suggestion rows + the "write own" row.
    private var totalRows: Int { visibleCount + 1 }
    /// The index of the "Write your own…" row (last position).
    private var writeOwnIndex: Int { visibleCount }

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
            Text(promptTitle)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Palette.body)

            if isAway {
                awayContent
            } else if isLoading {
                loadingContent
            } else if hasSuggestions && editing {
                editingField
                HStack {
                    Text("↵ save · esc cancel")
                    Spacer()
                    Text("editing #\(selectedIndex + 1)")
                }
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(Palette.bodyFaint)
                .padding(.top, 4)
            } else if hasSuggestions {
                VStack(spacing: 4) {
                    ForEach(Array(suggestions.prefix(3).enumerated()), id: \.offset) { idx, s in
                        Button {
                            onConfirm(s)
                        } label: {
                            suggestionRow(idx: idx, suggestion: s)
                        }
                        .buttonStyle(.plain)
                    }
                    Button {
                        startWritingOwn()
                    } label: {
                        writeOwnRow(idx: writeOwnIndex)
                    }
                    .buttonStyle(.plain)
                }
                HStack {
                    Text("↑↓ · ↵ confirm · E edit · 4 type · S skip")
                    Spacer()
                    Text(selectedIndex == writeOwnIndex
                         ? "type"
                         : "\(selectedIndex + 1)/\(visibleCount)")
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
        // Reserve the notch's vertical space at the top so content lives
        // entirely below the hardware notch.
        .padding(.top, notchHeight + 14)
        .padding(.bottom, 12)
        .frame(width: notchWidth + shoulderInset * 2)
        .background(
            // Shoulders rise alongside the notch to the screen top, with
            // small rounded outer "wings" that flare softly at the top.
            NotchWrappingShape(
                notchWidth: notchWidth,
                notchHeight: notchHeight,
                notchCornerRadius: 10,
                bottomCornerRadius: 22,
                topCornerRadius: 22
            )
            .fill(Color.black)
        )
        // Match hit-testing to the visible shape so clicks in the transparent
        // shoulder corners pass through (and trigger click-outside dismissal).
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
        // Grow from the notch: start narrow + flat, anchored to the top edge,
        // and spring out to full size with a fade-in.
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
            scheduleAutoDismissIfNeeded()
        }
        .onDisappear {
            autoDismissTask?.cancel()
        }
        .onChange(of: state.status) { _, _ in
            scheduleAutoDismissIfNeeded()
        }
    }

    private var promptTitle: String {
        if isLoading { return "Thinking…" }
        if isAway { return "Looks like you were away" }
        return "What were you doing?"
    }

    @ViewBuilder
    private var awayContent: some View {
        Text("No calendar events and little app activity this hour.")
            .font(.system(size: 11))
            .foregroundStyle(Palette.bodyDim)
        HStack(spacing: 8) {
            Button("Skip") { markInteraction(); onSkip() }
                .buttonStyle(.bordered)
            Button("Log anyway") { markInteraction(); startWritingOwn() }
                .buttonStyle(.borderedProminent)
                .tint(Palette.accent)
        }
        .padding(.top, 4)
        if editing {
            editingField
            HStack {
                Text("↵ save · esc cancel")
                Spacer()
            }
            .font(.system(size: 9, design: .monospaced))
            .foregroundStyle(Palette.bodyFaint)
        }
        HStack {
            Text("S skip")
            Spacer()
        }
        .font(.system(size: 9, design: .monospaced))
        .foregroundStyle(Palette.bodyFaint)
    }

    private func markInteraction() {
        userInteracted = true
        autoDismissTask?.cancel()
    }

    private func scheduleAutoDismissIfNeeded() {
        autoDismissTask?.cancel()
        guard case .ready = state.status, hasSuggestions else { return }
        autoDismissTask = Task {
            try? await Task.sleep(for: .seconds(30))
            guard !Task.isCancelled, !userInteracted else { return }
            let top = suggestions.first
            onDraft(top)
        }
    }

    private func draftTopAndDismiss() {
        markInteraction()
        onDraft(suggestions.first)
    }

    @ViewBuilder
    private var loadingContent: some View {
        HStack(spacing: 10) {
            ProgressView()
                .controlSize(.small)
                .scaleEffect(0.85)
                .tint(Palette.accent)
            VStack(alignment: .leading, spacing: 1) {
                Text("Asking your AI provider…")
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.bodyDim)
                Text("Local reasoning models can take a moment.")
                    .font(.system(size: 9))
                    .foregroundStyle(Palette.bodyFaint)
            }
            Spacer()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.04))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.white.opacity(0.06), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 6))
        HStack {
            Text("esc cancel")
            Spacer()
            Text("loading…")
        }
        .font(.system(size: 9, design: .monospaced))
        .foregroundStyle(Palette.bodyFaint)
        .padding(.top, 4)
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

    private var editingField: some View {
        InlineEditField(
            text: $editText,
            placeholder: "Edit…",
            onSubmit: { commitEdit() },
            onCancel: { cancelEdit() }
        )
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Palette.accent.opacity(0.08))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Palette.accent.opacity(0.45), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private func startEditing() {
        markInteraction()
        guard hasSuggestions, selectedIndex < visibleCount,
              suggestions.indices.contains(selectedIndex) else { return }
        editText = suggestions[selectedIndex].text
        editingWriteOwn = false
        editing = true
    }

    private func startWritingOwn() {
        markInteraction()
        editText = ""
        editingWriteOwn = true
        editing = true
    }

    private func commitEdit() {
        let trimmed = editText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            editing = false
            editingWriteOwn = false
            return
        }
        let result: Suggestion
        if editingWriteOwn {
            result = Suggestion(
                text: trimmed,
                rank: 1,
                providerID: "user-typed",
                rationale: nil
            )
        } else {
            guard suggestions.indices.contains(selectedIndex) else {
                editing = false
                return
            }
            let original = suggestions[selectedIndex]
            // Preserve the original provider id/rank; only the user-edited text changes.
            result = Suggestion(
                text: trimmed,
                rank: original.rank,
                providerID: original.providerID,
                rationale: original.rationale
            )
        }
        editing = false
        editingWriteOwn = false
        onConfirm(result)
    }

    private func cancelEdit() {
        editing = false
        editingWriteOwn = false
        editText = ""
    }

    private func submitFreeText() {
        markInteraction()
        let trimmed = freeText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        onConfirm(
            Suggestion(text: trimmed, rank: 1, providerID: "user-typed", rationale: nil)
        )
    }

    private func confirmSelected() {
        markInteraction()
        guard hasSuggestions else { return }
        if selectedIndex == writeOwnIndex {
            startWritingOwn()
            return
        }
        guard suggestions.indices.contains(selectedIndex) else { return }
        onConfirm(suggestions[selectedIndex])
    }

    private func moveSelection(by delta: Int) {
        guard totalRows > 0 else { return }
        let n = totalRows
        selectedIndex = ((selectedIndex + delta) % n + n) % n
    }

    private var shortcutOverlay: some View {
        ZStack {
            if isLoading {
                Button("") { onEscape() }
                    .keyboardShortcut(.escape, modifiers: [])
            } else if isAway {
                Button("") { onSkip() }
                    .keyboardShortcut(KeyEquivalent("s"), modifiers: [])
                Button("") { onEscape() }
                    .keyboardShortcut(.escape, modifiers: [])
            } else if hasSuggestions && editing {
                // In edit mode: Return commits, Esc cancels back to suggestions.
                // The TextField's onSubmit also commits, but the button covers
                // the case where focus isn't in the field.
                Button("") { commitEdit() }
                    .keyboardShortcut(.return, modifiers: [])
                Button("") { cancelEdit() }
                    .keyboardShortcut(.escape, modifiers: [])
            } else if hasSuggestions {
                Button("") { confirmSelected() }
                    .keyboardShortcut(.return, modifiers: [])
                Button("") { moveSelection(by: -1) }
                    .keyboardShortcut(.upArrow, modifiers: [])
                Button("") { moveSelection(by: 1) }
                    .keyboardShortcut(.downArrow, modifiers: [])
                Button("") { if suggestions.indices.contains(0) { onConfirm(suggestions[0]) } }
                    .keyboardShortcut(KeyEquivalent("1"), modifiers: [])
                Button("") { if suggestions.indices.contains(1) { onConfirm(suggestions[1]) } }
                    .keyboardShortcut(KeyEquivalent("2"), modifiers: [])
                Button("") { if suggestions.indices.contains(2) { onConfirm(suggestions[2]) } }
                    .keyboardShortcut(KeyEquivalent("3"), modifiers: [])
                Button("") { startWritingOwn() }
                    .keyboardShortcut(KeyEquivalent("4"), modifiers: [])
                Button("") { startEditing() }
                    .keyboardShortcut(KeyEquivalent("e"), modifiers: [])
                Button("") { markInteraction(); onSkip() }
                    .keyboardShortcut(KeyEquivalent("s"), modifiers: [])
                Button("") { onEscape() }
                    .keyboardShortcut(.escape, modifiers: [])
            } else {
                Button("") { markInteraction(); submitFreeText() }
                    .keyboardShortcut(.return, modifiers: [])
                Button("") { markInteraction(); onSkip() }
                    .keyboardShortcut(KeyEquivalent("s"), modifiers: [])
                Button("") { onEscape() }
                    .keyboardShortcut(.escape, modifiers: [])
            }
        }
        .opacity(0)
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func writeOwnRow(idx: Int) -> some View {
        let isSelected = idx == selectedIndex
        HStack(spacing: 8) {
            Image(systemName: "pencil")
                .font(.system(size: 10))
                .foregroundStyle(isSelected ? Palette.accent : Palette.bodyFaint)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(isSelected ? Palette.accent.opacity(0.18) : Color.white.opacity(0.08))
                .cornerRadius(3)
            Text("Write your own…")
                .font(.system(size: 11))
                .italic()
                .foregroundStyle(Palette.bodyFaint)
                .lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(isSelected ? Palette.accent.opacity(0.10) : Color.white.opacity(0.04))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(isSelected ? Palette.accent.opacity(0.4) : Color.white.opacity(0.06), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .contentShape(Rectangle())
        .onHover { hovering in
            if hovering { selectedIndex = idx }
        }
    }

    @ViewBuilder
    private func suggestionRow(idx: Int, suggestion: Suggestion) -> some View {
        let isSelected = idx == selectedIndex
        HStack(spacing: 8) {
            Text("\(idx + 1)")
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(isSelected ? Palette.accent : Palette.bodyFaint)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(isSelected ? Palette.accent.opacity(0.18) : Color.white.opacity(0.08))
                .cornerRadius(3)
            Text(suggestion.text)
                .font(.system(size: 11))
                .foregroundStyle(Palette.body)
                .lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(isSelected ? Palette.accent.opacity(0.10) : Color.white.opacity(0.04))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(isSelected ? Palette.accent.opacity(0.4) : Color.white.opacity(0.06), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .contentShape(Rectangle())
        .onHover { hovering in
            if hovering { selectedIndex = idx }
        }
    }
}
