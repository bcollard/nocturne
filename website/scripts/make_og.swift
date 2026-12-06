// Renders website/assets/og-image.png (1200x630) from code.
// Usage: swift website/scripts/make_og.swift <icon.png> <output.png>
import AppKit

let args = CommandLine.arguments
guard args.count == 3, let icon = NSImage(contentsOfFile: args[1]) else {
    FileHandle.standardError.write(Data("usage: make_og.swift <icon.png> <output.png>\n".utf8)); exit(2)
}
let W = 1200, H = 630
guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: W, pixelsHigh: H, bitsPerSample: 8,
    samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
    let ctx = NSGraphicsContext(bitmapImageRep: rep) else { exit(1) }
NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = ctx
ctx.imageInterpolation = .high

let bounds = NSRect(x: 0, y: 0, width: W, height: H)
NSGradient(colors: [NSColor(calibratedRed: 0.10, green: 0.09, blue: 0.20, alpha: 1),
                    NSColor(calibratedRed: 0.22, green: 0.24, blue: 0.62, alpha: 1)])?.draw(in: bounds, angle: -35)

// A large crescent moon and a few stars on the right, echoing the icon.
let moonRect = NSRect(x: 760, y: 130, width: 360, height: 360)
NSColor(calibratedRed: 1.0, green: 0.86, blue: 0.48, alpha: 1).setFill()
NSBezierPath(ovalIn: moonRect).fill()
NSGraphicsContext.saveGraphicsState()
let cut = NSBezierPath(ovalIn: NSRect(x: 850, y: 190, width: 320, height: 320))
cut.addClip()
NSGradient(colors: [NSColor(calibratedRed: 0.10, green: 0.09, blue: 0.20, alpha: 1),
                    NSColor(calibratedRed: 0.22, green: 0.24, blue: 0.62, alpha: 1)])?.draw(in: bounds, angle: -35)
NSGraphicsContext.restoreGraphicsState()
NSColor.white.setFill()
for (x, y, r) in [(1080.0, 540.0, 9.0), (700.0, 520.0, 5.0), (1140.0, 330.0, 6.0), (640.0, 160.0, 4.0)] {
    NSBezierPath(ovalIn: NSRect(x: x - r, y: y - r, width: r * 2, height: r * 2)).fill()
}

icon.draw(in: NSRect(x: 84, y: 388, width: 132, height: 132))

func serif(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    if let d = base.fontDescriptor.withDesign(.serif), let f = NSFont(descriptor: d, size: size) { return f }
    return base
}
func draw(_ text: String, at p: NSPoint, font: NSFont, color: NSColor) {
    (text as NSString).draw(at: p, withAttributes: [.font: font, .foregroundColor: color])
}
draw("Nocturne", at: NSPoint(x: 80, y: 250), font: serif(112, .bold), color: .white)
draw("Keep your Mac awake", at: NSPoint(x: 84, y: 160), font: NSFont.systemFont(ofSize: 40, weight: .medium),
     color: NSColor(white: 1, alpha: 0.92))
draw("from the menu bar.", at: NSPoint(x: 84, y: 108), font: NSFont.systemFont(ofSize: 40, weight: .medium),
     color: NSColor(white: 1, alpha: 0.92))
draw("Open-source menu bar app for macOS", at: NSPoint(x: 84, y: 48),
     font: NSFont.systemFont(ofSize: 24, weight: .regular), color: NSColor(white: 1, alpha: 0.6))

NSGraphicsContext.restoreGraphicsState()
guard let png = rep.representation(using: .png, properties: [:]) else { exit(1) }
try png.write(to: URL(fileURLWithPath: args[2]))
print("wrote \(args[2])")
