import AppKit

/// Upmantle's production vector artwork, derived from the supplied brand boards.
/// No font glyphs, glossy overlays or embedded background in the menu bar symbol.
enum BrandArtwork {
    static func drawSymbol(in rect: NSRect, color: NSColor) {
        NSGraphicsContext.saveGraphicsState()
        let transform = NSAffineTransform()
        transform.translateX(by: rect.minX, yBy: rect.minY)
        transform.scaleX(by: rect.width, yBy: rect.height)
        transform.concat()
        let ring = NSBezierPath()
        ring.move(to: NSPoint(x: 0.79, y: 0.66))
        ring.line(to: NSPoint(x: 0.734, y: 0.711))
        ring.appendArc(withCenter: NSPoint(x: 0.5, y: 0.5), radius: 0.315, startAngle: 42, endAngle: 354, clockwise: false)
        ring.lineWidth = 0.073; ring.lineCapStyle = .round; ring.lineJoinStyle = .round
        color.setStroke(); ring.stroke()
        let head = NSBezierPath()
        head.move(to: NSPoint(x: 0.665, y: 0.672))
        head.line(to: NSPoint(x: 0.79, y: 0.66))
        head.line(to: NSPoint(x: 0.778, y: 0.785))
        head.lineWidth = 0.073; head.lineCapStyle = .round; head.lineJoinStyle = .round
        head.stroke()
        let upload = NSBezierPath()
        upload.move(to: NSPoint(x: 0.5, y: 0.375))
        upload.line(to: NSPoint(x: 0.5, y: 0.615))
        upload.move(to: NSPoint(x: 0.405, y: 0.525))
        upload.line(to: NSPoint(x: 0.5, y: 0.62))
        upload.line(to: NSPoint(x: 0.595, y: 0.525))
        upload.lineWidth = 0.073; upload.lineCapStyle = .round; upload.lineJoinStyle = .round
        upload.stroke()
        NSGraphicsContext.restoreGraphicsState()
    }
    static func drawApplicationIcon(in rect: NSRect, dark: Bool = false) {
        let side = min(rect.width, rect.height)
        let tile = rect.insetBy(dx: side * 0.09, dy: side * 0.09)
        let shape = NSBezierPath(roundedRect: tile, xRadius: side * 0.185, yRadius: side * 0.185)
        let color = dark ? NSColor(srgbRed: 24/255, green: 32/255, blue: 43/255, alpha: 1) : NSColor(srgbRed: 0, green: 122/255, blue: 1, alpha: 1)
        let top = dark ? NSColor(srgbRed: 0.15, green: 0.19, blue: 0.24, alpha: 1) : NSColor(srgbRed: 0.08, green: 0.63, blue: 1, alpha: 1)
        NSGradient(starting: top, ending: color)?.draw(in: shape, angle: -90)
        drawSymbol(in: tile.insetBy(dx: tile.width * 0.10, dy: tile.height * 0.10), color: .white)
    }
    static let applicationImage = NSImage(size: NSSize(width: 128, height: 128), flipped: false) { rect in
        drawApplicationIcon(in: rect)
        return true
    }
    static let darkApplicationImage = NSImage(size: NSSize(width: 128, height: 128), flipped: false) { rect in
        drawApplicationIcon(in: rect, dark: true)
        return true
    }
    static let menuImage: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
            drawSymbol(in: rect.insetBy(dx: 0.4, dy: 0.4), color: .black)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Upmantle"
        return image
    }()
}
