import AppKit
// Ikon: langit senja, ufuk, dan matahari terbenam. Pemakaian: swift make-icon.swift <folder.iconset>
let out = CommandLine.arguments[1]
func draw(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(px) / 1024, box = NSRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s)
    func c(_ v: Int) -> NSColor { NSColor(red: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1) }
    NSBezierPath(roundedRect: box, xRadius: 185 * s, yRadius: 185 * s).addClip()
    NSGradient(colors: [c(0x35265F), c(0xD9704A)])!.draw(in: box, angle: -90)
    c(0xFFDDA6).setFill()
    NSBezierPath(ovalIn: NSRect(x: 352 * s, y: 240 * s, width: 320 * s, height: 320 * s)).fill()
    c(0x1E1A3C).setFill()
    NSRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 280 * s).fill()
    return rep.representation(using: .png, properties: [:])!
}
for n in [16, 32, 128, 256, 512] {
    try draw(n).write(to: URL(fileURLWithPath: "\(out)/icon_\(n)x\(n).png"))
    try draw(n * 2).write(to: URL(fileURLWithPath: "\(out)/icon_\(n)x\(n)@2x.png"))
}
