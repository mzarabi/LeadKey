// Renders the app icon PNGs into the asset catalog.
// Usage: swift scripts/make-icon.swift
import AppKit

let output = URL(filePath: "LeadKey/Resources/Assets.xcassets/AppIcon.appiconset")
let menuBarOutput = URL(filePath: "LeadKey/Resources/Assets.xcassets/MenuBarIcon.imageset")

/// The ⌘ glyph, centered on the origin: a square whose sides run out into four loops.
func commandGlyph() -> CGPath {
    let glyph = CGMutablePath()
    for v: CGFloat in [-90, 90] {
        glyph.move(to: CGPoint(x: -160, y: v)); glyph.addLine(to: CGPoint(x: 160, y: v))
        glyph.move(to: CGPoint(x: v, y: -160)); glyph.addLine(to: CGPoint(x: v, y: 160))
    }
    for (cx, cy): (CGFloat, CGFloat) in [(160, 160), (-160, -160), (160, -160), (-160, 160)] {
        // Each loop is three quarters of a circle; the quarter facing the middle is left open.
        let start = atan2(-cy, -cx) + .pi / 4
        let center = CGPoint(x: cx, y: cy)
        glyph.move(to: CGPoint(x: cx + 70 * cos(start), y: cy + 70 * sin(start)))
        glyph.addArc(center: center, radius: 70, startAngle: start, endAngle: start + .pi * 1.5, clockwise: false)
    }
    return glyph
}

// A template image: only alpha matters, so the glyph and dot are cut out of a solid keycap.
func renderMenuBar(scale: Int) -> Data {
    let pixels = 18 * scale
    let cg = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    cg.translateBy(x: 0, y: CGFloat(pixels))
    cg.scaleBy(x: CGFloat(scale), y: -CGFloat(scale))
    // Pull everything in from the edges a little.
    cg.translateBy(x: 9, y: 9)
    cg.scaleBy(x: 0.906, y: 0.906)
    cg.translateBy(x: -9, y: -9)

    cg.addPath(CGPath(roundedRect: CGRect(x: 1, y: 1, width: 16, height: 16), cornerWidth: 4, cornerHeight: 4, transform: nil))
    cg.setFillColor(.black)
    cg.fillPath()

    cg.setBlendMode(.clear)
    cg.saveGState()
    cg.translateBy(x: 9, y: 9)
    cg.scaleBy(x: 0.0184, y: 0.0184)
    cg.addPath(commandGlyph())
    cg.setLineWidth(61)
    cg.setLineCap(.round)
    cg.strokePath()
    cg.restoreGState()
    cg.fillEllipse(in: CGRect(x: 14.15 - 0.92, y: 3.85 - 0.92, width: 1.84, height: 1.84))

    return NSBitmapImageRep(cgImage: cg.makeImage()!).representation(using: .png, properties: [:])!
}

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

    // Everything below is laid out on a 1024 grid with y pointing down, like the design file.
    let cg = NSGraphicsContext.current!.cgContext
    cg.translateBy(x: 0, y: size)
    cg.scaleBy(x: size / 1024, y: -size / 1024)

    cg.setFillColor(CGColor(srgbRed: 0xF7 / 255, green: 0xF7 / 255, blue: 0xF9 / 255, alpha: 1))
    cg.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))

    cg.addPath(CGPath(roundedRect: CGRect(x: 242, y: 242, width: 540, height: 540), cornerWidth: 120, cornerHeight: 120, transform: nil))
    cg.setFillColor(CGColor(srgbRed: 0x2C / 255, green: 0x2D / 255, blue: 0x33 / 255, alpha: 1))
    cg.fillPath()

    cg.saveGState()
    cg.translateBy(x: 512, y: 512)
    cg.scaleBy(x: 0.64, y: 0.64)
    cg.addPath(commandGlyph())
    cg.setStrokeColor(.white)
    cg.setLineWidth(72)
    cg.setLineCap(.round)
    cg.strokePath()
    cg.restoreGState()

    cg.setFillColor(CGColor(srgbRed: 1, green: 0x7A / 255, blue: 0x3D / 255, alpha: 1))
    cg.fillEllipse(in: CGRect(x: 700 - 26, y: 324 - 26, width: 52, height: 52))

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

try FileManager.default.createDirectory(at: menuBarOutput, withIntermediateDirectories: true)
var menuBarImages: [[String: String]] = []
for scale in [1, 2] {
    let name = "menubar@\(scale)x.png"
    try renderMenuBar(scale: scale).write(to: menuBarOutput.appending(path: name))
    menuBarImages.append(["idiom": "mac", "scale": "\(scale)x", "filename": name])
}
let menuBarContents: [String: Any] = [
    "images": menuBarImages,
    "info": ["author": "xcode", "version": 1],
    "properties": ["template-rendering-intent": "template"],
]
try JSONSerialization.data(withJSONObject: menuBarContents, options: [.prettyPrinted, .sortedKeys])
    .write(to: menuBarOutput.appending(path: "Contents.json"))
print("Wrote the menu bar icon")
