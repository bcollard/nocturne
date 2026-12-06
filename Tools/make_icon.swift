// Renders AppIcon.iconset from code so the repository carries no binary blobs.
// Usage: swift Tools/make_icon.swift <output.iconset>

import AppKit
import Foundation

let arguments = CommandLine.arguments
guard arguments.count == 2 else {
    FileHandle.standardError.write(Data("usage: make_icon.swift <output.iconset>\n".utf8))
    exit(2)
}
let outputDirectory = URL(fileURLWithPath: arguments[1])
try? FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

/// macOS icons are drawn inside a rounded square with this corner ratio.
let cornerRatio: CGFloat = 0.2237

func drawIcon(size: Int) -> Data? {
    let side = CGFloat(size)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    guard let context = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    context.imageInterpolation = .high

    // Leave the standard margin macOS expects around an app icon's artwork.
    let inset = side * 0.06
    let plate = NSRect(x: inset, y: inset, width: side - inset * 2, height: side - inset * 2)
    let shape = NSBezierPath(roundedRect: plate, xRadius: plate.width * cornerRatio, yRadius: plate.width * cornerRatio)

    // Night sky.
    let gradient = NSGradient(
        starting: NSColor(calibratedRed: 0.20, green: 0.22, blue: 0.48, alpha: 1),
        ending: NSColor(calibratedRed: 0.05, green: 0.06, blue: 0.18, alpha: 1)
    )
    gradient?.draw(in: shape, angle: -90)

    // Crescent moon: a full disc with a second disc of sky drawn over it.
    NSGraphicsContext.saveGraphicsState()
    shape.addClip()
    let moonRadius = plate.width * 0.27
    let moonCenter = NSPoint(x: plate.midX - plate.width * 0.04, y: plate.midY - plate.height * 0.02)
    let moon = NSBezierPath(ovalIn: NSRect(
        x: moonCenter.x - moonRadius, y: moonCenter.y - moonRadius,
        width: moonRadius * 2, height: moonRadius * 2
    ))
    let cutRadius = moonRadius * 0.86
    let cutCenter = NSPoint(x: moonCenter.x + moonRadius * 0.48, y: moonCenter.y + moonRadius * 0.30)
    let cut = NSBezierPath(ovalIn: NSRect(
        x: cutCenter.x - cutRadius, y: cutCenter.y - cutRadius,
        width: cutRadius * 2, height: cutRadius * 2
    ))
    NSColor(calibratedRed: 1.0, green: 0.86, blue: 0.48, alpha: 1).setFill()
    moon.fill()
    NSGraphicsContext.saveGraphicsState()
    cut.addClip()
    gradient?.draw(in: shape, angle: -90)
    NSGraphicsContext.restoreGraphicsState()
    NSGraphicsContext.restoreGraphicsState()

    // Three four-pointed stars in the open part of the sky.
    func star(at center: NSPoint, radius: CGFloat) {
        let path = NSBezierPath()
        let inner = radius * 0.28
        for index in 0..<8 {
            let angle = CGFloat(index) * .pi / 4 + .pi / 2
            let r = index.isMultiple(of: 2) ? radius : inner
            let point = NSPoint(x: center.x + cos(angle) * r, y: center.y + sin(angle) * r)
            index == 0 ? path.move(to: point) : path.line(to: point)
        }
        path.close()
        NSColor.white.setFill()
        path.fill()
    }
    star(at: NSPoint(x: plate.minX + plate.width * 0.72, y: plate.minY + plate.height * 0.74), radius: plate.width * 0.075)
    star(at: NSPoint(x: plate.minX + plate.width * 0.82, y: plate.minY + plate.height * 0.50), radius: plate.width * 0.045)
    star(at: NSPoint(x: plate.minX + plate.width * 0.60, y: plate.minY + plate.height * 0.86), radius: plate.width * 0.035)

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

// The set of sizes `iconutil` expects in an .iconset directory.
let variants: [(name: String, pixels: Int)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32),
    ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256),
    ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024),
]

for variant in variants {
    guard let data = drawIcon(size: variant.pixels) else {
        FileHandle.standardError.write(Data("failed to render \(variant.name)\n".utf8))
        exit(1)
    }
    try data.write(to: outputDirectory.appendingPathComponent("\(variant.name).png"))
}

print("wrote \(variants.count) icon variants to \(outputDirectory.path)")
