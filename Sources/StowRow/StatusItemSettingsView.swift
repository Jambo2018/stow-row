import AppKit

final class StatusItemSettingsView: NSView {
    var openSettings: (() -> Void)?

    static func isSettingsClick(_ event: NSEvent?, controlPressed: Bool) -> Bool {
        switch event?.type {
        case .rightMouseDown, .rightMouseUp:
            return true
        case .leftMouseDown, .leftMouseUp:
            return controlPressed || event?.modifierFlags.contains(.control) == true
        default:
            return false
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        // Pass the primary click through to the status button's existing action.
        guard Self.isSettingsClick(NSApp.currentEvent, controlPressed: NSEvent.modifierFlags.contains(.control)) else {
            return nil
        }
        return super.hitTest(point)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // On macOS 27 the menu bar forwards the secondary press to the view.
    override func rightMouseDown(with event: NSEvent) { openSettings?() }
    override func rightMouseUp(with event: NSEvent) {}
    override func mouseDown(with event: NSEvent) {
        if Self.isSettingsClick(event, controlPressed: NSEvent.modifierFlags.contains(.control)) {
            openSettings?()
        } else {
            super.mouseDown(with: event)
        }
    }
    override func mouseUp(with event: NSEvent) {}
}
