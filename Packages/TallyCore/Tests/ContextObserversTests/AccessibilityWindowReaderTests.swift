import Testing
@testable import ContextObservers

@Suite("AccessibilityWindowReader")
struct AccessibilityWindowReaderTests {
    @Test("isTrusted returns a Bool without crashing")
    func isTrustedReturnsBool() {
        let reader = AccessibilityWindowReader()
        _ = reader.isTrusted
    }

    @Test("titleForFrontmostWindow returns nil when given pid 0")
    func titleForFrontmostWindowReturnsNilForInvalidPID() {
        let reader = AccessibilityWindowReader()
        let title = reader.titleForFrontmostWindow(ofProcess: 0)
        #expect(title == nil)
    }
}
