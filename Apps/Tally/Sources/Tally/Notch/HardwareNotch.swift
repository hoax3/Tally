import AppKit

public struct HardwareNotch: Sendable {
    public init() {}

    @MainActor
    public func notchFrame(on screen: NSScreen) -> CGRect? {
        guard screen.safeAreaInsets.top > 0 else { return nil }
        let height = screen.safeAreaInsets.top
        let y = screen.frame.maxY - height

        // The hardware notch is centered on the display. Derive width from the
        // auxiliary regions when sensible, otherwise fall back to a reasonable
        // default. Always position centered on screen.frame.midX so the panel
        // never drifts even if the auxiliary regions report unexpected values.
        var width: CGFloat = 200
        if
            let left = screen.auxiliaryTopLeftArea,
            let right = screen.auxiliaryTopRightArea
        {
            let derived = right.minX - left.maxX
            if derived > 50 && derived < 400 {
                width = derived
            }
        }
        let x = screen.frame.midX - width / 2
        guard width > 0 else { return nil }
        return CGRect(x: x, y: y, width: width, height: height)
    }
}
