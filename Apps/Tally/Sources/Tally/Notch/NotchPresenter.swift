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
        onEdit: @escaping () -> Void = {},
        onSkip: @escaping () -> Void = {}
    ) {
        guard let screen = NSScreen.main else { return }

        let wrappedConfirm: (Suggestion) -> Void = { [weak self] s in
            self?.dismiss()
            onConfirm(s)
        }
        let wrappedEdit: () -> Void = { [weak self] in
            self?.dismiss()
            onEdit()
        }
        let wrappedSkip: () -> Void = { [weak self] in
            self?.dismiss()
            onSkip()
        }

        if let notch = hardware.notchFrame(on: screen) {
            let card = NotchCard(
                hourLabel: hourLabel,
                suggestions: suggestions,
                onConfirm: wrappedConfirm,
                onEdit: wrappedEdit,
                onSkip: wrappedSkip
            )
            let p = NotchPanel(content: card, anchorRect: notch, expandedSize: CGSize(width: 380, height: 160))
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
            let p = NotchPanel(content: pill, anchorRect: anchor, expandedSize: CGSize(width: 440, height: 44))
            panel = p
            p.makeKeyAndOrderFront(nil)
        }
    }

    func dismiss() {
        panel?.orderOut(nil)
        panel = nil
    }
}
