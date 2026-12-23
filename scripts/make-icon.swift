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

    // A keyboard: a light slab with three rows of keys and a space bar. The home keys F and J are blue, with their
    // bumps. Small sizes get fewer, bigger keys so the shape still reads as a keyboard.
    let small = s <= 64
    let inset: CGFloat = small ? 0.06 : 0.09
    let slab = NSRect(x: body.minX + body.width * inset, y: body.minY + body.height * (small ? 0.16 : 0.2),
                      width: body.width * (1 - inset * 2), height: body.height * (small ? 0.64 : 0.56))
    let slabR = slab.height * 0.12
    NSGraphicsContext.saveGraphicsState()
    let slabShadow = NSShadow()
    slabShadow.shadowColor = color(0x0B1E4A, 0.4)
    slabShadow.shadowBlurRadius = s * 0.03
    slabShadow.shadowOffset = NSSize(width: 0, height: -s * 0.02)
    slabShadow.set()
    color(0xC9D7F7).setFill()
    NSBezierPath(roundedRect: slab, xRadius: slabR, yRadius: slabR).fill()
    NSGraphicsContext.restoreGraphicsState()
    let top = NSRect(x: slab.minX, y: slab.minY + slab.height * 0.04, width: slab.width, height: slab.height * 0.96)
    NSGradient(colors: [color(0xFFFFFF), color(0xEEF3FE)])?
        .draw(in: NSBezierPath(roundedRect: top, xRadius: slabR, yRadius: slabR), angle: -90)

    // Rows from the top: key count and how far the row starts in (in key widths), like a real keyboard's stagger.
    let columns: CGFloat = small ? 4 : 10
    let rows: [(count: Int, offset: CGFloat)] = small ? [(4, 0), (4, 0), (3, 0.5)] : [(10, 0), (9, 0.3), (8, 0.75)]
    let homeRow = 1
    let homeKeys: Set<Int> = small ? [0, 3] : [3, 6]   // F and J
    let pad = top.width * (small ? 0.07 : 0.06)
    let pitch = (top.width - pad * 2) / columns
    let gap = pitch * (small ? 0.2 : 0.14)
    let rowCount = CGFloat(rows.count + 1)
    let rowPitch = (top.height - pad * 2) / rowCount
    func key(_ rect: NSRect, home: Bool) {
        let r = min(rect.width, rect.height) * 0.22
        (home ? color(0x1A45B0) : color(small ? 0x7F99DD : 0xA9BCEB)).setFill()
        NSBezierPath(roundedRect: rect, xRadius: r, yRadius: r).fill()
        let face = NSRect(x: rect.minX, y: rect.minY + rect.height * 0.14, width: rect.width, height: rect.height * 0.86)
        (home ? color(0x2F6FEA) : color(small ? 0xA9BDF0 : 0xD3DEF8)).setFill()
        NSBezierPath(roundedRect: face, xRadius: r, yRadius: r).fill()
        if home {
            let bumpW = face.width * 0.42, bumpH = max(face.height * 0.1, 1)
            let bump = NSRect(x: face.midX - bumpW / 2, y: face.minY + face.height * 0.24, width: bumpW, height: bumpH)
            color(0xFFFFFF, 0.95).setFill()
            NSBezierPath(roundedRect: bump, xRadius: bumpH / 2, yRadius: bumpH / 2).fill()
        }
    }
    for (index, row) in rows.enumerated() {
        let y = top.maxY - pad - rowPitch * CGFloat(index + 1)
        for k in 0..<row.count {
            let x = top.minX + pad + pitch * (row.offset + CGFloat(k))
            key(NSRect(x: x + gap / 2, y: y + gap / 2, width: pitch - gap, height: rowPitch - gap),
                home: index == homeRow && homeKeys.contains(k))
        }
    }
    // Space bar, centred under the letters.
    let spaceW = pitch * (small ? 2.5 : 5.5)
    let spaceY = top.maxY - pad - rowPitch * rowCount
    key(NSRect(x: top.midX - spaceW / 2 + gap / 2, y: spaceY + gap / 2, width: spaceW - gap, height: rowPitch - gap),
        home: false)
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
