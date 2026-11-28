import AppKit

// App Store "Header" creative asset, 3840×1646 (21:9).
// Key art stays inside the centered 1646×661 safe area; sides are decoration.
// Usage: swift Tools/header_asset.swift <screenshots dir> <output png>
let W: CGFloat = 3840, H: CGFloat = 1646
let accent = NSColor(srgbRed: 1.0, green: 0.28, blue: 0.21, alpha: 1)
let green = NSColor(srgbRed: 0.24, green: 0.86, blue: 0.44, alpha: 1)
let gold = NSColor(srgbRed: 1.0, green: 0.78, blue: 0.22, alpha: 1)

func rounded(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
    let base = NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
    if let d = base.fontDescriptor.withDesign(.rounded), let f = NSFont(descriptor: d, size: size) { return f }
    return base
}

let dir = CommandLine.arguments[1], out = CommandLine.arguments[2]
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W), pixelsHigh: Int(H),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
rep.size = NSSize(width: W, height: H)
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

NSGradient(colors: [NSColor(srgbRed: 0.12, green: 0.12, blue: 0.155, alpha: 1),
                    NSColor(srgbRed: 0.035, green: 0.035, blue: 0.05, alpha: 1)])!
    .draw(in: NSRect(x: 0, y: 0, width: W, height: H), angle: -90)

func glow(_ c: NSColor, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ a: CGFloat) {
    NSGradient(colors: [c.withAlphaComponent(a), c.withAlphaComponent(0)])!
        .draw(fromCenter: NSPoint(x: x, y: y), radius: 0, toCenter: NSPoint(x: x, y: y), radius: r, options: [])
}
glow(accent, W / 2, H / 2, 1300, 0.34)
glow(green, 700, 500, 900, 0.10)
glow(gold, 3150, 500, 900, 0.10)

// Phones on the sides, tilted and partly off the safe area.
func phone(_ file: String, cx: CGFloat, cy: CGFloat, width: CGFloat, angle: CGFloat, alpha: CGFloat) {
    guard let img = NSImage(contentsOfFile: "\(dir)/\(file)") else { return }
    let h = width * 2868 / 1320
    NSGraphicsContext.current?.saveGraphicsState()
    let t = NSAffineTransform(); t.translateX(by: cx, yBy: cy); t.rotate(byDegrees: angle); t.concat()
    let r = NSRect(x: -width / 2, y: -h / 2, width: width, height: h)
    let bezel = r.insetBy(dx: -20, dy: -20)
    NSGraphicsContext.current?.saveGraphicsState()
    let sh = NSShadow(); sh.shadowColor = NSColor.black.withAlphaComponent(0.8)
    sh.shadowBlurRadius = 80; sh.shadowOffset = NSSize(width: 0, height: -25); sh.set()
    NSColor(srgbRed: 0.10, green: 0.10, blue: 0.13, alpha: 1).setFill()
    NSBezierPath(roundedRect: bezel, xRadius: 110, yRadius: 110).fill()
    NSGraphicsContext.current?.restoreGraphicsState()
    let edge = NSBezierPath(roundedRect: bezel, xRadius: 110, yRadius: 110)
    edge.lineWidth = 4; NSColor.white.withAlphaComponent(0.15).setStroke(); edge.stroke()
    NSBezierPath(roundedRect: r, xRadius: 92, yRadius: 92).addClip()
    img.draw(in: r, from: .zero, operation: .sourceOver, fraction: alpha)
    NSGraphicsContext.current?.restoreGraphicsState()
}
phone("04-journal.png", cx: 560, cy: 640, width: 620, angle: 10, alpha: 0.85)
phone("05-benchmarks.png", cx: 1180, cy: 980, width: 640, angle: 4, alpha: 0.95)
phone("03-summary-pr.png", cx: 2660, cy: 980, width: 640, angle: -4, alpha: 0.95)
phone("06-settings.png", cx: 3280, cy: 640, width: 620, angle: -10, alpha: 0.85)

// Center: giant landscape-style clock card (the safe area is 1646×661).
let safe = NSRect(x: (W - 1646) / 2, y: (H - 661) / 2, width: 1646, height: 661)
let card = safe.insetBy(dx: 20, dy: 10)
NSGraphicsContext.current?.saveGraphicsState()
let sh = NSShadow(); sh.shadowColor = NSColor.black.withAlphaComponent(0.7)
sh.shadowBlurRadius = 90; sh.shadowOffset = NSSize(width: 0, height: -30); sh.set()
NSColor(srgbRed: 0.07, green: 0.07, blue: 0.09, alpha: 0.96).setFill()
NSBezierPath(roundedRect: card, xRadius: 90, yRadius: 90).fill()
NSGraphicsContext.current?.restoreGraphicsState()
let cardEdge = NSBezierPath(roundedRect: card, xRadius: 90, yRadius: 90)
cardEdge.lineWidth = 5; NSColor.white.withAlphaComponent(0.18).setStroke(); cardEdge.stroke()

let label = NSAttributedString(string: "EMOM  ·  ROUND 7/10", attributes: [
    .font: rounded(74, .heavy), .foregroundColor: green, .kern: 4])
label.draw(at: NSPoint(x: card.midX - label.size().width / 2, y: card.maxY - 140))

let clock = NSAttributedString(string: "0:42", attributes: [
    .font: rounded(400, .bold), .foregroundColor: NSColor.white])
clock.draw(at: NSPoint(x: card.midX - clock.size().width / 2, y: card.midY - clock.size().height / 2 - 30))

// Progress bar
let bar = NSRect(x: card.minX + 120, y: card.minY + 70, width: card.width - 240, height: 22)
NSColor(srgbRed: 0.24, green: 0.86, blue: 0.44, alpha: 0.22).setFill()
NSBezierPath(roundedRect: bar, xRadius: 11, yRadius: 11).fill()
green.setFill()
NSBezierPath(roundedRect: NSRect(x: bar.minX, y: bar.minY, width: bar.width * 0.3, height: bar.height), xRadius: 11, yRadius: 11).fill()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print(out)
