import AppKit
import SwiftUI

final class NotchPanel<Content: View>: NSPanel {
    private let hosting: NSHostingController<Content>

    init(content: Content, anchorRect: CGRect, expandedSize: CGSize) {
        hosting = NSHostingController(rootView: content)
        let initialFrame = NSRect(
            x: anchorRect.midX - expandedSize.width / 2,
            y: anchorRect.minY - expandedSize.height + anchorRect.height,
            width: expandedSize.width,
            height: expandedSize.height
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
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    func updateContent(_ content: Content) {
        hosting.rootView = content
    }
}
