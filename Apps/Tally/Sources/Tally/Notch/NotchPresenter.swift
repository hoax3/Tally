import AppKit
import SwiftUI
import TallyKit

@MainActor
final class NotchPresenter {
    private let hardware = HardwareNotch()
    private var panel: NSPanel?

    func show(
        hourLabel: String,
        suggestions: [Suggestion],
        onConfirm: @escaping (Suggestion) -> Void,
        onSkip: @escaping () -> Void = {},
        /// Called when the panel closes for ANY reason (confirm, skip, edit,
        /// click-outside, Escape). Useful for chaining catch-up prompts.
        onClose: @escaping () -> Void = {}
    ) {
        guard let screen = NSScreen.main else { return }

        // onClose can be reached via multiple paths: user action (confirm /
        // skip / edit), Escape, or click-outside. Dismissing the panel also
        // fires windowDidResignKey, which would route back here a second time.
        // Use a once-guard so onClose fires exactly once per show() call.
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
        // Escape + click-outside close the panel without persisting anything.
        let wrappedDismiss: () -> Void = { [weak self] in
            self?.dismiss()
            closeGuard.fire()
        }

        if let notch = hardware.notchFrame(on: screen) {
            let shoulderInset: CGFloat = 110
            let panelWidth = notch.width + shoulderInset * 2
            let card = NotchCard(
                hourLabel: hourLabel,
                suggestions: suggestions,
                onConfirm: wrappedConfirm,
                onSkip: wrappedSkip,
                onDismiss: wrappedDismiss,
                notchWidth: notch.width,
                notchHeight: notch.height,
                shoulderInset: shoulderInset
            )
            let p = NotchPanel(content: card, anchorRect: notch, width: panelWidth)
            p.onResignKey = wrappedDismiss
            panel = p
            p.makeKeyAndOrderFront(nil)
        } else {
            let pill = HUDPill(
                suggestions: suggestions,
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
            p.onResignKey = wrappedDismiss
            panel = p
            p.makeKeyAndOrderFront(nil)
        }
    }

    func dismiss() {
        panel?.orderOut(nil)
        panel = nil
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
