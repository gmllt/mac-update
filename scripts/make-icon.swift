import AppKit
let output = CommandLine.arguments[1]
let sizes = [16, 32, 128, 256, 512]
try FileManager.default.createDirectory(atPath: output, withIntermediateDirectories: true)
for base in sizes {
    for scale in [1, 2] {
        let size = base * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        let s = CGFloat(size)
        let rect = NSRect(x: s * 0.055, y: s * 0.055, width: s * 0.89, height: s * 0.89)
        let background = NSBezierPath(roundedRect: rect, xRadius: s * 0.20, yRadius: s * 0.20)
        NSGradient(starting: NSColor(calibratedRed: 0.12, green: 0.57, blue: 0.98, alpha: 1), ending: NSColor(calibratedRed: 0.14, green: 0.27, blue: 0.78, alpha: 1))!.draw(in: background, angle: -65)
        let ring = NSBezierPath()
        ring.appendArc(withCenter: NSPoint(x: s * 0.5, y: s * 0.51), radius: s * 0.24, startAngle: 45, endAngle: 335)
        ring.lineWidth = s * 0.075; ring.lineCapStyle = .round
        NSColor.white.setStroke(); ring.stroke()
        let arrow = NSBezierPath()
        arrow.move(to: NSPoint(x: s * 0.62, y: s * 0.76))
        arrow.line(to: NSPoint(x: s * 0.74, y: s * 0.64))
        arrow.line(to: NSPoint(x: s * 0.58, y: s * 0.62))
        arrow.close(); NSColor.white.setFill(); arrow.fill()
        NSGraphicsContext.restoreGraphicsState()
        let data = bitmap.representation(using: .png, properties: [:])!
        let suffix = scale == 2 ? "@2x" : ""
        try data.write(to: URL(fileURLWithPath: output).appendingPathComponent("icon_\(base)x\(base)\(suffix).png"))
    }
}
