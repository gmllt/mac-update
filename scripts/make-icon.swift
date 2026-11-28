import AppKit

@main struct IconGenerator {
    static func png(size: Int, draw: (NSRect) -> Void) -> Data {
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        draw(NSRect(x: 0, y: 0, width: size, height: size))
        NSGraphicsContext.restoreGraphicsState()
        return bitmap.representation(using: .png, properties: [:])!
    }
    static func main() throws {
        let output = URL(fileURLWithPath: CommandLine.arguments[1])
        let previews = URL(fileURLWithPath: CommandLine.arguments[2])
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: previews, withIntermediateDirectories: true)
        for base in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let suffix = scale == 2 ? "@2x" : ""
                try png(size: base * scale, draw: { BrandArtwork.drawApplicationIcon(in: $0) }).write(to: output.appendingPathComponent("icon_\(base)x\(base)\(suffix).png"))
            }
        }
        try png(size: 1024, draw: { BrandArtwork.drawApplicationIcon(in: $0) }).write(to: previews.appendingPathComponent("AppIcon.png"))
        try png(size: 1024, draw: { BrandArtwork.drawApplicationIcon(in: $0, dark: true) }).write(to: previews.appendingPathComponent("AppIcon-Dark.png"))
        let catalog = URL(fileURLWithPath: "packaging/Assets.xcassets")
        let appSet = catalog.appendingPathComponent("AppIcon.appiconset")
        try FileManager.default.createDirectory(at: appSet, withIntermediateDirectories: true)
        var images: [[String: Any]] = []
        for base in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                for dark in [false, true] {
                    let filename = "icon_\(base)x\(base)_\(scale)x" + (dark ? "-dark" : "") + ".png"
                    try png(size: base * scale) { BrandArtwork.drawApplicationIcon(in: $0, dark: dark) }.write(to: appSet.appendingPathComponent(filename))
                    var item: [String: Any] = ["idiom": "mac", "size": "\(base)x\(base)", "scale": "\(scale)x", "filename": filename]
                    if dark { item["appearances"] = [["appearance": "luminosity", "value": "dark"]] }
                    images.append(item)
                }
            }
        }
        let info: [String: Any] = ["version": 1, "author": "xcode"]
        try JSONSerialization.data(withJSONObject: ["images": images, "info": info], options: [.prettyPrinted, .sortedKeys]).write(to: appSet.appendingPathComponent("Contents.json"))
        try JSONSerialization.data(withJSONObject: ["info": info], options: [.prettyPrinted, .sortedKeys]).write(to: catalog.appendingPathComponent("Contents.json"))
        for (name, color) in [("MenuBar-Light", NSColor.black), ("MenuBar-Dark", NSColor.white)] {
            let board = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 720, pixelsHigh: 200, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: board)
        for (x, background, ink, title) in [(CGFloat(0), NSColor(srgbRed: 0.96, green: 0.97, blue: 0.98, alpha: 1), NSColor.black, "Clair"), (CGFloat(360), NSColor(srgbRed: 0.13, green: 0.14, blue: 0.16, alpha: 1), NSColor.white, "Sombre")] {
            background.setFill(); NSRect(x: x, y: 0, width: 360, height: 200).fill()
            (title as NSString).draw(at: NSPoint(x: x + 24, y: 140), withAttributes: [.font: NSFont.systemFont(ofSize: 22, weight: .medium), .foregroundColor: ink])
            BrandArtwork.drawSymbol(in: NSRect(x: x + 24, y: 60, width: 36, height: 36), color: ink)
            BrandArtwork.drawSymbol(in: NSRect(x: x + 100, y: 42, width: 72, height: 72), color: ink)
            ("18 pt · 2×" as NSString).draw(at: NSPoint(x: x + 24, y: 18), withAttributes: [.font: NSFont.systemFont(ofSize: 16), .foregroundColor: ink.withAlphaComponent(0.6)])
        }
        NSGraphicsContext.restoreGraphicsState()
        try board.representation(using: .png, properties: [:])!.write(to: previews.appendingPathComponent("MenuBar-Preview.png"))
        try png(size: 36) { rect in BrandArtwork.drawSymbol(in: rect.insetBy(dx: 0.8, dy: 0.8), color: color) }.write(to: previews.appendingPathComponent(name + ".png"))
        }
        try png(size: 36) { rect in BrandArtwork.drawSymbol(in: rect.insetBy(dx: 0.8, dy: 0.8), color: .black) }.write(to: previews.appendingPathComponent("MenuBar-Template.png"))
    }
}
