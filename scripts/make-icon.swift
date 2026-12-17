// Draws Clutch's app icon (an original basketball on a dark tile) to build/icon.png.
// Run: swift scripts/make-icon.swift [out.png] [full]
// "full" draws a square, edge-to-edge tile for iOS, which rounds the corners itself.
import AppKit

let size: CGFloat = 1024
let img = NSImage(size: NSSize(width: size, height: size))
img.lockFocus()
let ctx = NSGraphicsContext.current!.cgContext

let full = CommandLine.arguments.contains("full")
// Rounded dark tile (macOS icon grid: ~10% margin, ~22% corner radius), or the whole square for iOS
let tile = full ? CGRect(x: 0, y: 0, width: size, height: size) : CGRect(x: 100, y: 100, width: 824, height: 824)
let tilePath = full ? CGPath(rect: tile, transform: nil)
  : CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)
ctx.saveGState()
ctx.addPath(tilePath); ctx.clip()
let bg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
  colors: [CGColor(red: 0.16, green: 0.16, blue: 0.18, alpha: 1), CGColor(red: 0.05, green: 0.05, blue: 0.06, alpha: 1)] as CFArray,
  locations: [0, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 512, y: tile.maxY), end: CGPoint(x: 512, y: tile.minY), options: [])

// Ball
let c = CGPoint(x: 512, y: 512), r: CGFloat = full ? 330 : 300
let ball = CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)
ctx.saveGState()
ctx.addEllipse(in: ball); ctx.clip()
let orange = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
  colors: [CGColor(red: 1.0, green: 0.62, blue: 0.25, alpha: 1), CGColor(red: 0.86, green: 0.36, blue: 0.08, alpha: 1)] as CFArray,
  locations: [0, 1])!
ctx.drawRadialGradient(orange, startCenter: CGPoint(x: c.x - 110, y: c.y + 120), startRadius: 0,
  endCenter: c, endRadius: r + 40, options: [.drawsAfterEndLocation])

// Seams
ctx.setStrokeColor(CGColor(red: 0.12, green: 0.06, blue: 0.03, alpha: 1))
ctx.setLineWidth(22); ctx.setLineCap(.round)
ctx.move(to: CGPoint(x: c.x, y: c.y - r)); ctx.addLine(to: CGPoint(x: c.x, y: c.y + r))      // vertical
ctx.move(to: CGPoint(x: c.x - r, y: c.y)); ctx.addLine(to: CGPoint(x: c.x + r, y: c.y))      // horizontal
ctx.strokePath()
for side: CGFloat in [-1, 1] {                                                               // side curves
  ctx.move(to: CGPoint(x: c.x + side * r * 0.62, y: c.y + r))
  ctx.addCurve(to: CGPoint(x: c.x + side * r * 0.62, y: c.y - r),
    control1: CGPoint(x: c.x + side * r * 0.18, y: c.y + r * 0.35),
    control2: CGPoint(x: c.x + side * r * 0.18, y: c.y - r * 0.35))
  ctx.strokePath()
}
ctx.restoreGState()
ctx.setStrokeColor(CGColor(red: 0.12, green: 0.06, blue: 0.03, alpha: 1)); ctx.setLineWidth(16)
ctx.strokeEllipse(in: ball.insetBy(dx: 8, dy: 8))
ctx.restoreGState()
img.unlockFocus()

let rep = NSBitmapImageRep(data: img.tiffRepresentation!)!
let paths = CommandLine.arguments.dropFirst().filter { $0 != "full" }
let out = URL(fileURLWithPath: paths.first ?? "build/icon.png")
try! rep.representation(using: .png, properties: [:])!.write(to: out)
print("wrote", out.path)
