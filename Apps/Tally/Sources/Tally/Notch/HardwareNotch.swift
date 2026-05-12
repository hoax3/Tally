import AppKit

public struct HardwareNotch: Sendable {
    public init() {}

    @MainActor
    public func notchFrame(on screen: NSScreen) -> CGRect? {
        guard screen.safeAreaInsets.top > 0 else { return nil }
        guard
            let left = screen.auxiliaryTopLeftArea,
            let right = screen.auxiliaryTopRightArea
        else { return nil }
        let x = left.maxX
        let width = right.minX - left.maxX
        let height = screen.safeAreaInsets.top
        let y = screen.frame.maxY - height
        guard width > 0, height > 0 else { return nil }
        return CGRect(x: x, y: y, width: width, height: height)
    }
}
