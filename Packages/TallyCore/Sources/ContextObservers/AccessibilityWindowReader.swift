import Foundation
import ApplicationServices

public struct AccessibilityWindowReader: Sendable {
    public init() {}

    public var isTrusted: Bool {
        AXIsProcessTrusted()
    }

    public func requestTrust() {
        let prompt = "AXTrustedCheckOptionPrompt" as CFString
        let options = [prompt: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    public func titleForFrontmostWindow(ofProcess pid: pid_t) -> String? {
        guard pid > 0 else { return nil }
        let app = AXUIElementCreateApplication(pid)

        var focusedWindow: AnyObject?
        let windowResult = AXUIElementCopyAttributeValue(
            app,
            kAXFocusedWindowAttribute as CFString,
            &focusedWindow
        )
        guard windowResult == .success, let window = focusedWindow else { return nil }

        let axElement = window as! AXUIElement
        var title: AnyObject?
        let titleResult = AXUIElementCopyAttributeValue(
            axElement,
            kAXTitleAttribute as CFString,
            &title
        )
        guard titleResult == .success, let str = title as? String else { return nil }
        return str
    }
}
