import AppKit
import SwiftUI

final class NotchPanel<Content: View>: NSPanel, NSWindowDelegate {
    private let hosting: NSHostingController<Content>
    /// Called when the panel loses key status (e.g. the user clicks outside).
    var onResignKey: (() -> Void)?

    init(content: Content, anchorRect: CGRect, width: CGFloat) {
        hosting = NSHostingController(rootView: content)

        // Force SwiftUI to lay out into a bounded space so fittingSize reports
        // the real content height. Without this, sizeThatFits with an unbounded
        // proposal returns the proposal itself, leaving the panel too tall and
        // the card visually centered inside it (the "gap" between notch and card).
        hosting.view.translatesAutoresizingMaskIntoConstraints = false
        let widthConstraint = hosting.view.widthAnchor.constraint(equalToConstant: width)
        widthConstraint.isActive = true
        hosting.view.layoutSubtreeIfNeeded()
        let measured = hosting.view.fittingSize.height
        widthConstraint.isActive = false
        hosting.view.translatesAutoresizingMaskIntoConstraints = true

        let fittingHeight = measured > 0 ? measured : 200

        // Anchor the panel's TOP at the screen top (= the notch's top).
        // The card reserves notchHeight at the top so content lives below the
        // hardware notch, and the shoulders extend up alongside the notch.
        let initialFrame = NSRect(
            x: anchorRect.midX - width / 2,
            y: anchorRect.maxY - fittingHeight,
            width: width,
            height: fittingHeight
        )
        super.init(
            contentRect: initialFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .statusBar
        isMovableByWindowBackground = false
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        contentViewController = hosting
        ignoresMouseEvents = false
        self.delegate = self
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    func updateContent(_ content: Content) {
        hosting.rootView = content
    }

    // MARK: - NSWindowDelegate

    func windowDidResignKey(_ notification: Notification) {
        onResignKey?()
    }
}
