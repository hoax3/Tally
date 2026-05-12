import Testing
import AppKit
@testable import Tally

@Suite("HardwareNotch")
struct HardwareNotchTests {
    @Test("notchFrame returns a CGRect or nil without crashing for the main screen")
    @MainActor
    func mainScreenIsHandled() {
        let detector = HardwareNotch()
        guard let screen = NSScreen.main else { return }
        _ = detector.notchFrame(on: screen)
    }
}
