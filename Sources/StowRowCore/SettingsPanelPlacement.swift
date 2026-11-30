import CoreGraphics

public enum SettingsPanelPlacement {
    public static func isMenuBarPoint(_ point: CGPoint, on screen: CGRect, visibleFrame: CGRect) -> Bool {
        let menuBarBottom = min(visibleFrame.maxY, screen.maxY - 24)
        return point.x >= screen.minX && point.x < screen.maxX &&
            point.y >= menuBarBottom && point.y <= screen.maxY
    }

    public static func frame(size: CGSize, in visibleFrame: CGRect, anchorX: CGFloat?) -> CGRect {
        let horizontalInset = min(visibleFrame.width / 2, 8)
        let topInset = min(visibleFrame.height, 4)
        let bottomInset = min(visibleFrame.height - topInset, 8)
        let width = min(size.width, visibleFrame.width - 2 * horizontalInset)
        let height = min(size.height, visibleFrame.height - topInset - bottomInset)
        let left = visibleFrame.minX + horizontalInset
        let right = visibleFrame.maxX - horizontalInset
        let preferredX = anchorX.map { $0 - width / 2 } ?? right - width
        let x = min(max(preferredX, left), right - width)
        return CGRect(x: x, y: visibleFrame.maxY - topInset - height, width: width, height: height)
    }
}
