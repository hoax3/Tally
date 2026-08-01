import AppKit
import Foundation

/// Opens the public GitHub Releases page. v1 does not use Sparkle —
/// updates come from Releases downloads or `brew upgrade --cask tally`.
enum UpdaterController {
    static let releasesURL = URL(string: "https://github.com/hoax3/Tally/releases")!
    static let repoURL = URL(string: "https://github.com/hoax3/Tally")!

    static func checkForUpdates() {
        NSWorkspace.shared.open(releasesURL)
    }

    static func openRepository() {
        NSWorkspace.shared.open(repoURL)
    }
}
