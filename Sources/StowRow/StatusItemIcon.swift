import AppKit

enum StatusItemIcon {
    static let expanded = make(collapsed: false)
    static let collapsed = make(collapsed: true)

    static func badged(_ base: NSImage) -> NSImage {
        let image = NSImage(size: NSSize(width: 21, height: 16), flipped: false) { _ in
            base.draw(at: .zero, from: .zero, operation: .sourceOver, fraction: 1)
            NSColor.black.setFill()
            NSBezierPath(ovalIn: NSRect(x: 16, y: 11, width: 5, height: 5)).fill()
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func make(collapsed: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 16, height: 16), flipped: true) { _ in
            let outline = NSBezierPath(roundedRect: NSRect(x: 1, y: 1, width: 14, height: 14),
                                       xRadius: 3.2, yRadius: 3.2)
            let shape = NSBezierPath()
            shape.windingRule = .evenOdd
            shape.append(outline)
            shape.appendOval(in: NSRect(x: 3, y: 3, width: 3.5, height: 3.5))

            if !collapsed {
                // Clip the diagonal opening to the shared silhouette.
                let opening = NSBezierPath()
                opening.move(to: NSPoint(x: 0, y: 13.8))
                opening.line(to: NSPoint(x: 13.8, y: 0))
                opening.line(to: NSPoint(x: 18.2, y: 0))
                opening.line(to: NSPoint(x: 0, y: 18.2))
                opening.close()
                shape.append(opening)

                let diamond = NSBezierPath()
                diamond.move(to: NSPoint(x: 11.25, y: 9.15))
                diamond.line(to: NSPoint(x: 13.35, y: 11.25))
                diamond.line(to: NSPoint(x: 11.25, y: 13.35))
                diamond.line(to: NSPoint(x: 9.15, y: 11.25))
                diamond.close()
                shape.append(diamond)
            }

            NSGraphicsContext.saveGraphicsState()
            outline.addClip()
            NSColor.black.setFill()
            shape.fill()
            NSGraphicsContext.restoreGraphicsState()
            return true
        }
        image.isTemplate = true
        return image
    }
}
