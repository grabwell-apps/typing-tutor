// Draws the app icon at every size macOS needs and writes an .iconset folder.
// Usage: swift scripts/make-icon.swift <output.iconset>
import AppKit

let output = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.iconset")
try? FileManager.default.removeItem(at: output)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func drawIcon(in canvas: CGRect) {
    let s = canvas.width
    // macOS icon grid: the body fills ~80% of the canvas, leaving room for the shadow.
    let body = canvas.insetBy(dx: s * 0.1, dy: s * 0.1)
    let bodyPath = NSBezierPath(roundedRect: body, xRadius: body.width * 0.225, yRadius: body.width * 0.225)

    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = color(0x0B1E4A, 0.35)
    shadow.shadowBlurRadius = s * 0.025
    shadow.shadowOffset = NSSize(width: 0, height: -s * 0.012)
    shadow.set()
    color(0x2563D9).setFill()
    bodyPath.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGraphicsContext.saveGraphicsState()
    bodyPath.addClip()
    NSGradient(colors: [color(0x5B9BFF), color(0x2563D9), color(0x1A45B0)], atLocations: [0, 0.55, 1],
               colorSpace: .sRGB)?.draw(in: body, angle: -90)
    // Soft light from the top.
    NSGradient(colors: [color(0xFFFFFF, 0.18), color(0xFFFFFF, 0)])?
        .draw(in: NSRect(x: body.minX, y: body.midY, width: body.width, height: body.height / 2), angle: -90)
    NSGraphicsContext.restoreGraphicsState()

    // Keycap: a side (darker) and a top face, slightly right of centre to leave room for motion lines.
    let capW = body.width * 0.46
    let capRect = NSRect(x: body.midX - capW / 2 + body.width * 0.06, y: body.midY - capW / 2 - body.width * 0.03,
                         width: capW, height: capW)
    let r = capW * 0.2
    NSGraphicsContext.saveGraphicsState()
    let capShadow = NSShadow()
    capShadow.shadowColor = color(0x0B1E4A, 0.35)
    capShadow.shadowBlurRadius = s * 0.03
    capShadow.shadowOffset = NSSize(width: 0, height: -s * 0.02)
    capShadow.set()
    color(0xC9D7F7).setFill()
    NSBezierPath(roundedRect: capRect, xRadius: r, yRadius: r).fill()
    NSGraphicsContext.restoreGraphicsState()

    let face = NSRect(x: capRect.minX + capW * 0.07, y: capRect.minY + capW * 0.13,
                      width: capW * 0.86, height: capW * 0.8)
    let facePath = NSBezierPath(roundedRect: face, xRadius: r * 0.8, yRadius: r * 0.8)
    NSGradient(colors: [color(0xFFFFFF), color(0xEEF3FE)])?.draw(in: facePath, angle: -90)

    // Home-row bump.
    let bumpW = face.width * 0.34
    let bump = NSRect(x: face.midX - bumpW / 2, y: face.minY + face.height * 0.22, width: bumpW, height: face.height * 0.075)
    color(0x2563D9).setFill()
    NSBezierPath(roundedRect: bump, xRadius: bump.height / 2, yRadius: bump.height / 2).fill()

    // Motion lines to the left of the key.
    color(0xFFFFFF, 0.9).setFill()
    let lineH = body.width * 0.045
    let lengths: [CGFloat] = [0.17, 0.24, 0.13]
    for (i, len) in lengths.enumerated() {
        let y = capRect.midY + (CGFloat(i) - 1) * lineH * 2.3 - lineH / 2
        let w = body.width * len
        let x = capRect.minX - body.width * 0.05 - w
        NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: lineH), xRadius: lineH / 2, yRadius: lineH / 2).fill()
    }
}

func writePNG(pixels: Int, name: String) throws {
    guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                                     samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                     bytesPerRow: 0, bitsPerPixel: 0) else { return }
    rep.size = NSSize(width: pixels, height: pixels)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current?.imageInterpolation = .high
    drawIcon(in: CGRect(x: 0, y: 0, width: pixels, height: pixels))
    NSGraphicsContext.restoreGraphicsState()
    try rep.representation(using: .png, properties: [:])?.write(to: output.appendingPathComponent(name))
}

for points in [16, 32, 128, 256, 512] {
    try writePNG(pixels: points, name: "icon_\(points)x\(points).png")
    try writePNG(pixels: points * 2, name: "icon_\(points)x\(points)@2x.png")
}
print("Wrote \(output.path)")
