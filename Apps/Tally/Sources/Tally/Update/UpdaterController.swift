import AppKit
import Foundation

/// Sparkle integration placeholder. See Update/README.md for wiring steps.
enum UpdaterController {
    static func checkForUpdates() {
        let alert = NSAlert()
        alert.messageText = "Updates not configured"
        alert.informativeText = "Sparkle is not linked yet. Follow Apps/Tally/Sources/Tally/Update/README.md to enable automatic updates."
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}

// When Sparkle is added:
// import Sparkle
// final class UpdaterController: NSObject {
//     private let updater = SPUStandardUpdaterController(
//         startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil
//     )
//     func checkForUpdates() { updater.checkForUpdates(nil) }
// }
