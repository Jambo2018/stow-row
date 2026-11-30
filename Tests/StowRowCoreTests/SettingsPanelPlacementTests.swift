import CoreGraphics
import Testing
@testable import StowRowCore

struct SettingsPanelPlacementTests {
    private let size = CGSize(width: 360, height: 552)

    @Test func anchorsBelowMenuBarAndClampsAtRightEdge() {
        let visible = CGRect(x: 0, y: 60, width: 1440, height: 810)
        let frame = SettingsPanelPlacement.frame(size: size, in: visible, anchorX: 1310)
        #expect(frame.maxY == visible.maxY - 4)
        #expect(frame.maxX == visible.maxX - 8)
        #expect(visible.contains(frame))
    }

    @Test func followsAnAnchorOnAnotherDisplay() {
        let display = CGRect(x: -1600, y: 180, width: 1600, height: 1000)
        let visible = CGRect(x: -1600, y: 180, width: 1600, height: 976)
        let anchor = CGPoint(x: -900, y: 1165)
        #expect(SettingsPanelPlacement.isMenuBarPoint(anchor, on: display, visibleFrame: visible))
        #expect(!SettingsPanelPlacement.isMenuBarPoint(CGPoint(x: -900, y: 800), on: display, visibleFrame: visible))
        #expect(SettingsPanelPlacement.frame(size: size, in: visible, anchorX: anchor.x).midX == anchor.x)
    }

    @Test func fitsOnASmallDisplayWithNoButtonCoordinates() {
        let visible = CGRect(x: 20, y: 40, width: 320, height: 350)
        let frame = SettingsPanelPlacement.frame(size: size, in: visible, anchorX: nil)
        #expect(frame == CGRect(x: 28, y: 48, width: 304, height: 338))
        #expect(visible.contains(frame))
    }
}
