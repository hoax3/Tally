import AppKit
import SwiftUI
import TallyKit

@MainActor
final class NotchPresenter {
    private let hardware = HardwareNotch()
    private var panel: NSPanel?
    /// Sibling clearer for the current panel's `onResignKey` handler. Stored
    /// alongside `panel` because `NotchPanel<Content>` is generic and can't be
    /// held as a non-parametric reference here. Set whenever `panel` is set.
    private var clearPanelResignKey: (() -> Void)?

    /// Tears down any panel currently on-screen before a new one takes its
    /// place. Clears `onResignKey` first so the act of ordering the old panel
    /// out doesn't fire its click-outside handler — which would otherwise
    /// re-invoke things like onDraft/onLater on the replaced panel.
    private func replaceExistingPanel() {
        clearPanelResignKey?()
        clearPanelResignKey = nil
        panel?.orderOut(nil)
        panel = nil
    }

    func show(
        hourLabel: String,
        state: CheckInPanelState,
        onConfirm: @escaping (Suggestion) -> Void,
        onSkip: @escaping () -> Void = {},
        /// Click-outside or 30s idle — persist top suggestion as draft.
        onDraft: @escaping (Suggestion?) -> Void = { _ in },
        /// Escape — close without persisting.
        onEscape: @escaping () -> Void = {},
        onClose: @escaping () -> Void = {}
    ) {
        guard let screen = NSScreen.main else { return }
        replaceExistingPanel()

        let closeGuard = OnceBox(onClose)

        let wrappedConfirm: (Suggestion) -> Void = { [weak self] s in
            self?.dismiss()
            onConfirm(s)
            closeGuard.fire()
        }
        let wrappedSkip: () -> Void = { [weak self] in
            self?.dismiss()
            onSkip()
            closeGuard.fire()
        }
        let wrappedDraft: (Suggestion?) -> Void = { [weak self] suggestion in
            self?.dismiss()
            onDraft(suggestion)
            closeGuard.fire()
        }
        let wrappedEscape: () -> Void = { [weak self] in
            self?.dismiss()
            onEscape()
            closeGuard.fire()
        }

        if let notch = hardware.notchFrame(on: screen) {
            let shoulderInset: CGFloat = 110
            let panelWidth = notch.width + shoulderInset * 2
            let card = NotchCard(
                hourLabel: hourLabel,
                state: state,
                onConfirm: wrappedConfirm,
                onSkip: wrappedSkip,
                onDraft: wrappedDraft,
                onEscape: wrappedEscape,
                notchWidth: notch.width,
                notchHeight: notch.height,
                shoulderInset: shoulderInset
            )
            let p = NotchPanel(content: card, anchorRect: notch, width: panelWidth)
            p.onResignKey = {
                if case .ready(let suggestions) = state.status, let top = suggestions.first {
                    wrappedDraft(top)
                } else {
                    wrappedEscape()
                }
            }
            panel = p
            clearPanelResignKey = { [weak p] in p?.onResignKey = nil }
            p.makeKeyAndOrderFront(nil)
        } else {
            // No notch — HUDPill fallback. The pill doesn't render a loading
            // state yet; render with whatever suggestions are currently set.
            let pillSuggestions: [Suggestion] = {
                if case .ready(let s) = state.status { return s }
                return []
            }()
            let pill = HUDPill(
                suggestions: pillSuggestions,
                onConfirm: wrappedConfirm,
                onSkip: wrappedSkip
            )
            let menuBarHeight = NSStatusBar.system.thickness
            let anchor = CGRect(
                x: screen.frame.midX - 200,
                y: screen.frame.maxY - menuBarHeight - 12,
                width: 400,
                height: 0
            )
            let p = NotchPanel(content: pill, anchorRect: anchor, width: 440)
            p.onResignKey = {
                if let top = pillSuggestions.first {
                    wrappedDraft(top)
                } else {
                    wrappedEscape()
                }
            }
            panel = p
            clearPanelResignKey = { [weak p] in p?.onResignKey = nil }
            p.makeKeyAndOrderFront(nil)
        }
    }

    func showMorningBrief(
        dayLabel: String,
        totalHours: Double,
        confirmedCount: Int,
        skippedCount: Int,
        topEntries: [TimeEntry],
        onOpenHistory: @escaping () -> Void,
        onClose: @escaping () -> Void = {}
    ) {
        guard let screen = NSScreen.main, let notch = hardware.notchFrame(on: screen) else { return }
        replaceExistingPanel()

        let closeGuard = OnceBox(onClose)
        let wrappedDismiss: () -> Void = { [weak self] in
            self?.dismiss()
            closeGuard.fire()
        }
        let wrappedOpenHistory: () -> Void = { [weak self] in
            self?.dismiss()
            onOpenHistory()
            closeGuard.fire()
        }

        let shoulderInset: CGFloat = 110
        let panelWidth = notch.width + shoulderInset * 2
        let card = MorningBriefCard(
            dayLabel: dayLabel,
            totalHours: totalHours,
            confirmedCount: confirmedCount,
            skippedCount: skippedCount,
            topEntries: topEntries,
            onOpenHistory: wrappedOpenHistory,
            onDismiss: wrappedDismiss,
            notchWidth: notch.width,
            notchHeight: notch.height,
            shoulderInset: shoulderInset
        )
        let p = NotchPanel(content: card, anchorRect: notch, width: panelWidth)
        p.onResignKey = wrappedDismiss
        panel = p
        clearPanelResignKey = { [weak p] in p?.onResignKey = nil }
        p.makeKeyAndOrderFront(nil)
    }

    func dismiss() {
        // Clear the handler first so orderOut's resign-key notification doesn't
        // double-fire the panel's click-outside callback (which would re-invoke
        // onDraft / onLater / etc. on a panel we've already chosen to close).
        clearPanelResignKey?()
        clearPanelResignKey = nil
        panel?.orderOut(nil)
        panel = nil
    }

    /// Shows the catch-up summary card. Exactly one of the callbacks will
    /// fire — and onClose always fires when the panel closes (via either
    /// button click or click-outside / Esc).
    func showCatchupSummary(
        missedCount: Int,
        hourLabels: [String],
        aiEnabled: Bool,
        onWalkThrough: @escaping () -> Void,
        onAutoDraft: @escaping () -> Void,
        onSetupAI: @escaping () -> Void,
        onLater: @escaping () -> Void,
        onClose: @escaping () -> Void = {}
    ) {
        guard let screen = NSScreen.main, let notch = hardware.notchFrame(on: screen) else {
            // No notch — fall back to onLater (we don't yet have an HUD-pill
            // variant for the summary).
            onLater()
            onClose()
            return
        }
        replaceExistingPanel()

        let closeGuard = OnceBox(onClose)

        let wrappedWalkThrough: () -> Void = { [weak self] in
            self?.dismiss()
            onWalkThrough()
            closeGuard.fire()
        }
        let wrappedAutoDraft: () -> Void = { [weak self] in
            self?.dismiss()
            onAutoDraft()
            closeGuard.fire()
        }
        let wrappedSetupAI: () -> Void = { [weak self] in
            self?.dismiss()
            onSetupAI()
            closeGuard.fire()
        }
        let wrappedLater: () -> Void = { [weak self] in
            self?.dismiss()
            onLater()
            closeGuard.fire()
        }

        let shoulderInset: CGFloat = 110
        let panelWidth = notch.width + shoulderInset * 2
        let card = CatchupSummaryCard(
            missedCount: missedCount,
            hourLabels: hourLabels,
            aiEnabled: aiEnabled,
            onWalkThrough: wrappedWalkThrough,
            onAutoDraft: wrappedAutoDraft,
            onSetupAI: wrappedSetupAI,
            onLater: wrappedLater,
            notchWidth: notch.width,
            notchHeight: notch.height,
            shoulderInset: shoulderInset
        )
        let p = NotchPanel(content: card, anchorRect: notch, width: panelWidth)
        p.onResignKey = wrappedLater  // click-outside == later
        panel = p
        clearPanelResignKey = { [weak p] in p?.onResignKey = nil }
        p.makeKeyAndOrderFront(nil)
    }
}

/// Single-use closure dispatcher. Calling `fire()` more than once is a no-op.
private final class OnceBox {
    private var block: (() -> Void)?
    init(_ block: @escaping () -> Void) { self.block = block }
    func fire() {
        let b = block
        block = nil
        b?()
    }
}
