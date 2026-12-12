// Renders the app icon PNGs into the asset catalog.
// Usage: swift scripts/make-icon.swift
import AppKit

let output = URL(filePath: "LeadKey/Resources/Assets.xcassets/AppIcon.appiconset")

func render(pixels: Int) -> Data {
    let size = CGFloat(pixels)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    // Standard macOS icon grid: an 824/1024 rounded rectangle, centered, with a soft drop shadow.
    let inset = size * 100 / 1024
    let rect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let shape = NSBezierPath(roundedRect: rect, xRadius: rect.width * 0.225, yRadius: rect.width * 0.225)

    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
    shadow.shadowBlurRadius = size * 0.02
    shadow.shadowOffset = NSSize(width: 0, height: -size * 0.01)
    NSGraphicsContext.saveGraphicsState()
    shadow.set()
    NSColor.black.setFill()
    shape.fill()
    NSGraphicsContext.restoreGraphicsState()
    shape.addClip()

    let gradient = NSGradient(colors: [
        NSColor(red: 0.36, green: 0.42, blue: 1.00, alpha: 1),
        NSColor(red: 0.55, green: 0.27, blue: 0.93, alpha: 1),
    ])!
    gradient.draw(in: rect, angle: -60)

    // Soft highlight across the top.
    let highlight = NSGradient(colors: [NSColor.white.withAlphaComponent(0.22), NSColor.white.withAlphaComponent(0)])!
    highlight.draw(in: CGRect(x: rect.minX, y: rect.midY, width: rect.width, height: rect.height / 2), angle: -90)

    // The ⌘ glyph with a key-press chevron, like "leader then keys".
    let config = NSImage.SymbolConfiguration(pointSize: size * 0.34, weight: .semibold)
        .applying(.init(paletteColors: [.white]))
    if let symbol = NSImage(systemSymbolName: "command", accessibilityDescription: nil)?
        .withSymbolConfiguration(config) {
        let s = symbol.size
        let origin = CGPoint(x: (size - s.width) / 2 - size * 0.05, y: (size - s.height) / 2 + size * 0.02)
        symbol.draw(in: CGRect(origin: origin, size: s))
    }
    let chevronConfig = NSImage.SymbolConfiguration(pointSize: size * 0.16, weight: .heavy)
        .applying(.init(paletteColors: [NSColor.white.withAlphaComponent(0.75)]))
    if let chevron = NSImage(systemSymbolName: "chevron.right", accessibilityDescription: nil)?
        .withSymbolConfiguration(chevronConfig) {
        let s = chevron.size
        chevron.draw(in: CGRect(x: size * 0.71 - s.width / 2, y: (size - s.height) / 2 + size * 0.02, width: s.width, height: s.height))
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

struct Slot { let points: Int; let scale: Int }
let slots = [16, 32, 128, 256, 512].flatMap { [Slot(points: $0, scale: 1), Slot(points: $0, scale: 2)] }

var images: [[String: String]] = []
for slot in slots {
    let name = "icon_\(slot.points)x\(slot.points)@\(slot.scale)x.png"
    try render(pixels: slot.points * slot.scale).write(to: output.appending(path: name))
    images.append(["idiom": "mac", "size": "\(slot.points)x\(slot.points)", "scale": "\(slot.scale)x", "filename": name])
}
let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
let json = try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
try json.write(to: output.appending(path: "Contents.json"))
print("Wrote \(slots.count) icons")
