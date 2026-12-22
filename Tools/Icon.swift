import AppKit

for size in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let n = size * scale
    let rep = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4,
      hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current!.cgContext.scaleBy(x: Double(n) / 1024, y: Double(n) / 1024)
    let tile = NSBezierPath(
      roundedRect: CGRect(x: 96, y: 96, width: 832, height: 832), xRadius: 200, yRadius: 200)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.24)
    shadow.shadowBlurRadius = 25 * Double(n) / 1024
    shadow.shadowOffset = CGSize(width: 0, height: -12 * Double(n) / 1024)
    shadow.set()
    NSColor.blue.setFill()
    tile.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(
      starting: NSColor(srgbRed: 0.29, green: 0.68, blue: 1, alpha: 1),
      ending: NSColor(srgbRed: 0.16, green: 0.22, blue: 0.93, alpha: 1))!.draw(in: tile, angle: -65)
    for first in [true, false] {
      let y: CGFloat = first ? 323 : 701
      (first ? NSColor(srgbRed: 0.43, green: 1, blue: 0.9, alpha: 1) : NSColor.white).set()
      let p = NSBezierPath()
      p.move(to: .init(x: 278, y: y))
      p.curve(
        to: .init(x: 746, y: 1024 - y), controlPoint1: .init(x: 504, y: y),
        controlPoint2: .init(x: 520, y: 1024 - y))
      p.lineWidth = 87
      p.lineCapStyle = .round
      p.stroke()
      NSBezierPath(ovalIn: CGRect(x: 674, y: 952 - y, width: 144, height: 144)).fill()
    }
    let path = ".build/XRoute.iconset/icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"
    try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
  }
}
