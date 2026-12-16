import AppKit

// Finder draws the app, alias and their labels. Reserve the middle for them.
let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let output = URL(fileURLWithPath: CommandLine.arguments[1])
guard let landscape = NSImage(contentsOf: root.appendingPathComponent("dmg-flash-river.png")),
      let brand = NSImage(contentsOf: root.appendingPathComponent("../icons/zflash-on-light.svg")) else {
    fatalError("Cannot load the ZFlash installer illustration or wordmark")
}
let size = NSSize(width: 660, height: 440)

func render(_ scale: Int) throws {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil,
        pixelsWide: Int(size.width) * scale, pixelsHigh: Int(size.height) * scale,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    bitmap.size = size
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = context
    context.imageInterpolation = .high
    landscape.draw(in: NSRect(origin: .zero, size: size))
    let wordmark = NSSize(width: 147, height: 36)
    brand.draw(in: NSRect(x: (size.width - wordmark.width) / 2, y: 369,
                          width: wordmark.width, height: wordmark.height))

    let message = NSMutableAttributedString(string: "Drag ZFlash to Applications to install.", attributes: [
        .font: NSFont.systemFont(ofSize: 17, weight: .regular),
        .foregroundColor: NSColor(srgbRed: 0.12, green: 0.19, blue: 0.24, alpha: 1)
    ])
    for word in ["ZFlash", "Applications"] {
        message.addAttribute(.font, value: NSFont.systemFont(ofSize: 17, weight: .semibold),
                             range: (message.string as NSString).range(of: word))
    }
    message.draw(at: NSPoint(x: (size.width - message.size().width) / 2, y: 316))

    // A single pen stroke, drawn from the app towards Applications.
    let p = NSBezierPath()
    p.move(to: NSPoint(x: 248, y: 241))
    p.line(to: NSPoint(x: 302, y: 241))
    p.line(to: NSPoint(x: 334, y: 260))
    p.line(to: NSPoint(x: 321, y: 224))
    p.line(to: NSPoint(x: 354, y: 241))
    p.line(to: NSPoint(x: 412, y: 241))
    p.move(to: NSPoint(x: 395, y: 258))
    p.line(to: NSPoint(x: 412, y: 241))
    p.line(to: NSPoint(x: 395, y: 224))
    p.lineWidth = 4
    p.lineCapStyle = .round
    p.lineJoinStyle = .round
    NSColor(srgbRed: 0.97, green: 0.31, blue: 0.02, alpha: 1).setStroke()
    p.stroke()

    let path = scale == 1 ? output : URL(fileURLWithPath: output.deletingPathExtension().path + "@2x.png")
    try bitmap.representation(using: .png, properties: [:])!.write(to: path)
}
try render(1)
try render(2)
