import AppKit
import SwiftUI
// Klik ×, tarik sudut resize, dan denyut "Tampilkan kartu", lewat event mouse ke jendela uji.
typealias Capture = @convention(c) (CGRect, CFArray, UInt32) -> Unmanaged<CGImage>?
let capture = unsafeBitCast(dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImageFromArray"), to: Capture.self)
final class Host: NSHostingView<CardView> { override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true } }
setlinebuf(stdout)
DispatchQueue.global().asyncAfter(deadline: .now() + 25) { print("GAGAL: tes macet lebih dari 25 detik"); _exit(2) }
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
Task { @MainActor in
    let m = WidgetModel(offset: 1)
    m.soundOn = false; m.resize(to: CardLayout.standard)
    let w = NSPanel(contentRect: NSRect(x: 100, y: 400, width: 348, height: 268), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    w.isOpaque = false; w.backgroundColor = .clear; w.level = .floating
    let host = Host(rootView: CardView(model: m)); host.sizingOptions = []; w.contentView = host
    w.orderFrontRegardless()
    var quit = 0
    m.onQuit = { quit += 1 }
    m.onSizeChange = { right, bottom in
        let o = w.frame, z = m.size
        w.setFrame(CGRect(x: right ? o.maxX - z.width : o.minX, y: bottom ? o.minY : o.maxY - z.height, width: z.width, height: z.height), display: true)
    }
    @MainActor func send(_ t: NSEvent.EventType, _ screen: CGPoint) async {
        ResizeEdges.pointer = { screen }
        w.sendEvent(NSEvent.mouseEvent(with: t, location: w.convertPoint(fromScreen: screen), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                       windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!)
        try? await Task.sleep(for: .milliseconds(12))
    }
    var ok = true
    /// Menarik sisi (x, y) sejauh d, lalu memastikan ukuran dan sisi seberangnya benar.
    @MainActor func drag(_ x: Int, _ y: Int, _ d: CGPoint, _ want: CGSize) async {
        m.resize(to: CardLayout.standard)
        w.setFrameOrigin(CGPoint(x: 500, y: 400))
        try? await Task.sleep(for: .milliseconds(100))
        let f = w.frame
        let a = CGPoint(x: x < 0 ? f.minX + 3 : x > 0 ? f.maxX - 3 : f.midX, y: y < 0 ? f.maxY - 3 : y > 0 ? f.minY + 3 : f.midY)
        await send(.leftMouseDown, a)
        for i in 1...15 { await send(.leftMouseDragged, CGPoint(x: a.x + d.x * CGFloat(i) / 15, y: a.y - d.y * CGFloat(i) / 15)) }
        await send(.leftMouseUp, CGPoint(x: a.x + d.x, y: a.y - d.y))
        let g = w.frame
        let anchored = (x < 0 ? g.maxX == f.maxX : g.minX == f.minX) && (y < 0 ? g.minY == f.minY : g.maxY == f.maxY)
        let good = g.size == want && anchored
        ok = ok && good
        print(good ? "ok   " : "GAGAL", "sisi", x, y, "->", g.size, anchored ? "" : "sisi seberang bergeser")
    }
    try? await Task.sleep(for: .seconds(1))
    await drag(1, 0, CGPoint(x: 150, y: 0), CGSize(width: 498, height: 268))
    await drag(-1, 0, CGPoint(x: -150, y: 0), CGSize(width: 498, height: 268))
    await drag(0, 1, CGPoint(x: 0, y: 170), CGSize(width: 348, height: 438))
    await drag(0, -1, CGPoint(x: 0, y: -170), CGSize(width: 348, height: 438))
    await drag(1, 1, CGPoint(x: 330, y: -200), CGSize(width: 678, height: 116))
    await drag(-1, -1, CGPoint(x: -60, y: 40), CGSize(width: 408, height: 228))
    await drag(1, -1, CGPoint(x: 60, y: -60), CGSize(width: 408, height: 328))
    await drag(-1, 1, CGPoint(x: 400, y: -400), CGSize(width: 300, height: 180))
    m.resize(to: CardLayout.standard)
    try? await Task.sleep(for: .milliseconds(200))
    m.callAttention()
    try? await Task.sleep(for: .milliseconds(170))
    var ids = [UnsafeRawPointer(bitPattern: UInt(w.windowNumber))]
    if let img = capture(.null, CFArrayCreate(nil, &ids, 1, nil)!, 1)?.takeRetainedValue() {
        try? NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
    }
    try? await Task.sleep(for: .seconds(1))
    let x = CGPoint(x: w.frame.maxX - 31, y: w.frame.maxY - 25)
    await send(.leftMouseDown, x); await send(.leftMouseUp, x)
    try? await Task.sleep(for: .milliseconds(200))
    let mini = CGPoint(x: x.x - 28, y: x.y)
    await send(.leftMouseDown, mini); await send(.leftMouseUp, mini)
    try? await Task.sleep(for: .milliseconds(200))
    print("klik ×:", quit, "| klik −:", m.minimized, "| teks menu bar:", m.menuBarText)
    exit(ok && quit == 1 && m.minimized ? 0 : 1)
}
app.run()
