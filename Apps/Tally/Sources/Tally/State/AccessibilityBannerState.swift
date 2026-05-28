import ApplicationServices
import Foundation

enum AccessibilityBannerState {
    private static let dismissedKey = "tally.accessibilityBanner.dismissed"

    static var shouldShow: Bool {
        !UserDefaults.standard.bool(forKey: dismissedKey)
            && !AXIsProcessTrusted()
    }

    static func dismiss() {
        UserDefaults.standard.set(true, forKey: dismissedKey)
    }
}
