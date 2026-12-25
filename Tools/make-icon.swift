import AppKit
import CoreGraphics

// App icon: a calm green with a gentle light-to-deep fall, and ONE white hand-drawn symbol — a flag on its pole,
// standing in the hole, with a ball beside it. 24-point grid, one 1.9 stroke with round ends, no fill, opaque on
// iPhone (TestFlight refuses transparency). Hand-drawn, because Apple's licence does not allow SF Symbols in app
// icons.   Run from the repo:  swift Tools/make-icon.swift
let top = CGColor(red: 0x2F / 255.0, green: 0xAE / 255.0, blue: 0x66 / 255.0, alpha: 1)
let bottom = CGColor(red: 0x1B / 255.0, green: 0x86 / 255.0, blue: 0x49 / 255.0, alpha: 1)
func symbol(_ ctx: CGContext) {
    // The pole: nearly straight, as if drawn by hand.
    let pole = CGMutablePath()
    pole.move(to: CGPoint(x: 8.9, y: 3.4))
    pole.addCurve(to: CGPoint(x: 9.1, y: 19.3), control1: CGPoint(x: 9.15, y: 8.6), control2: CGPoint(x: 8.85, y: 14.2))
    ctx.addPath(pole)
    // The flag: a pennant, its lower edge a little soft.
    let flag = CGMutablePath()
    flag.move(to: CGPoint(x: 9.0, y: 3.9))
    flag.addCurve(to: CGPoint(x: 18.3, y: 7.3), control1: CGPoint(x: 12.2, y: 4.6), control2: CGPoint(x: 15.4, y: 5.9))
    flag.addCurve(to: CGPoint(x: 9.05, y: 10.9), control1: CGPoint(x: 15.3, y: 8.9), control2: CGPoint(x: 12.1, y: 10.1))
    ctx.addPath(flag)
    // The hole: a flat, slightly uneven ellipse round the foot of the pole, open where the pole stands.
    let hole = CGMutablePath()
    hole.move(to: CGPoint(x: 7.2, y: 18.1))
    hole.addCurve(to: CGPoint(x: 3.6, y: 19.5), control1: CGPoint(x: 5.2, y: 18.3), control2: CGPoint(x: 3.7, y: 18.8))
    hole.addCurve(to: CGPoint(x: 9.2, y: 21.0), control1: CGPoint(x: 3.5, y: 20.4), control2: CGPoint(x: 6.0, y: 21.0))
    hole.addCurve(to: CGPoint(x: 14.5, y: 19.5), control1: CGPoint(x: 12.3, y: 21.0), control2: CGPoint(x: 14.6, y: 20.4))
    hole.addCurve(to: CGPoint(x: 10.9, y: 18.1), control1: CGPoint(x: 14.4, y: 18.8), control2: CGPoint(x: 12.9, y: 18.3))
    ctx.addPath(hole)
    // The ball.
    ctx.addEllipse(in: CGRect(x: 17.0, y: 16.4, width: 3.3, height: 3.3))
    ctx.setLineWidth(1.9); ctx.strokePath()
}
/// `tile`: the part of the canvas the coloured tile fills (1 = edge to edge, for iPhone; the Mac tile is smaller and rounded).
func draw(size: Int, tile: CGFloat, rounded: Bool, alpha: Bool) -> CGImage {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let info = alpha ? CGImageAlphaInfo.premultipliedLast.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: info)!
    let side = CGFloat(size) * tile, inset = (CGFloat(size) - side) / 2
    let rect = CGRect(x: inset, y: inset, width: side, height: side)
    ctx.saveGState()
    if rounded { ctx.addPath(CGPath(roundedRect: rect, cornerWidth: side * 0.2237, cornerHeight: side * 0.2237, transform: nil)); ctx.clip() } else { ctx.clip(to: rect) }
    let g = CGGradient(colorsSpace: cs, colors: [top, bottom] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: rect.maxY), end: CGPoint(x: 0, y: rect.minY), options: [])
    ctx.restoreGState()
    let share: CGFloat = 0.78, s = side * share / 24, off = inset + (side - 24 * s) / 2
    ctx.translateBy(x: off, y: CGFloat(size) - off)   // flip so the 24 grid reads top-down like an SVG
    ctx.scaleBy(x: s, y: -s)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    ctx.setLineCap(.round); ctx.setLineJoin(.round)
    symbol(ctx)
    return ctx.makeImage()!
}
let dir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("App/Resources/Assets.xcassets/AppIcon.appiconset")
try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
func write(_ img: CGImage, _ name: String) { try! NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent(name)) }
write(draw(size: 1024, tile: 1, rounded: false, alpha: false), "icon-1024.png")
for (name, px) in [("mac-16", 16), ("mac-16@2x", 32), ("mac-32", 32), ("mac-32@2x", 64), ("mac-128", 128), ("mac-128@2x", 256), ("mac-256", 256), ("mac-256@2x", 512), ("mac-512", 512), ("mac-512@2x", 1024)] {
    write(draw(size: px, tile: 0.805, rounded: true, alpha: true), name + ".png")
}
print("wrote icons to", dir.path)
