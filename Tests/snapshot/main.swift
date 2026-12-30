import AppKit
import SwiftUI
// Memotret kartu pada beberapa jam di atas latar terang & gelap (hanya jendela milik proses ini).
typealias Capture = @convention(c) (CGRect, CFArray, UInt32) -> Unmanaged<CGImage>?
let capture = unsafeBitCast(dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImageFromArray"), to: Capture.self)
setlinebuf(stdout)
DispatchQueue.global().asyncAfter(deadline: .now() + 25) { print("GAGAL: tes macet lebih dari 25 detik"); _exit(2) }
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let frame = NSRect(x: 60, y: 60, width: 1140, height: 620)
func window(_ r: NSRect, _ v: NSView) -> NSWindow {
    let w = NSWindow(contentRect: r, styleMask: .borderless, backing: .buffered, defer: false)
    w.isOpaque = false; w.backgroundColor = .clear; w.level = .floating; w.contentView = v
    w.isReleasedWhenClosed = false; w.orderFrontRegardless(); return w
}
struct Backdrop: View { var body: some View { HStack(spacing: 0) {
    LinearGradient(colors: [.white, Color(white: 0.85)], startPoint: .top, endPoint: .bottom)
    LinearGradient(colors: [.orange, .pink, .teal], startPoint: .topLeading, endPoint: .bottomTrailing)
    LinearGradient(colors: [.black, .indigo], startPoint: .top, endPoint: .bottom)
} } }
let back = window(frame, NSHostingView(rootView: Backdrop()))
// Argumen "bentuk": pendek-panjang, ringkas, tinggi, lebar.
let shapes: [(CGRect, String)] = !CommandLine.arguments.contains("bentuk") ? [] : [
    (CGRect(x: 16, y: 476, width: 664, height: 116), "MAGHRIB"), (CGRect(x: 808, y: 456, width: 300, height: 180), "09:00:00"),
    (CGRect(x: 16, y: 16, width: 300, height: 444), "04:40:00"), (CGRect(x: 332, y: 16, width: 460, height: 220), "09:00:00"),
    (CGRect(x: 332, y: 252, width: 300, height: 180), "21:00:00"), (CGRect(x: 808, y: 16, width: 316, height: 432), "MAGHRIB"),
]
let f = DateFormatter(); f.timeZone = PrayerCalculator.wib; f.dateFormat = "yyyy-MM-dd HH:mm:ss"
let maghrib = PrayerCalculator.times(on: Date(), city: City.all[shapes.isEmpty ? 0 : 4])[.maghrib]!
let day = f.string(from: Date()).prefix(10)
MainActor.assumeIsolated {
var models: [WidgetModel] = [], windows: [NSWindow] = []
let moments = shapes.isEmpty ? ["11:00:00", "16:30:00", "21:00:00", "MAGHRIB", "04:40:00", "09:00:00"] : shapes.map(\.1)
for (i, t) in moments.enumerated() {
    let date = t == "MAGHRIB" ? maghrib.addingTimeInterval(-2) : f.date(from: "\(day) \(t)")!
    let m = WidgetModel(offset: date.timeIntervalSinceNow)
    m.city = City.all[shapes.isEmpty ? 0 : 4]
    m.soundOn = false; m.muted = i == (shapes.isEmpty ? 1 : 0) ? [.isya] : []
    m.resize(to: shapes.isEmpty ? CardLayout.standard : shapes[i].0.size)
    models.append(m)
    if !shapes.isEmpty {
        let o = shapes[i].0.origin
        windows.append(window(NSRect(origin: CGPoint(x: frame.minX + o.x, y: frame.minY + o.y), size: m.size), NSHostingView(rootView: CardView(model: m))))
        continue
    }
    windows.append(window(NSRect(x: frame.minX + 16 + CGFloat(i % 3) * 380, y: frame.minY + 28 + CGFloat(1 - i / 3) * 296,
                                 width: 348, height: 268), NSHostingView(rootView: CardView(model: m))))
}
DispatchQueue.main.asyncAfter(deadline: .now() + 4.5) { MainActor.assumeIsolated {
    if !shapes.isEmpty { exit(0) }
    precondition(models[3].ringing == .maghrib, "pengingat Maghrib tidak menyala")
    models[3].dismiss(); precondition(models[3].ringing == nil && models[3].next.prayer == .isya)
    precondition(models[2].next.prayer == .subuh && models[2].next.date > models[2].now)
    print("logika pengingat OK"); exit(0)
} }
DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
    // Hanya daftar jendela sendiri: isi layar pengguna tidak pernah ikut terfoto.
    var ids = (windows.reversed() + [back]).map { UnsafeRawPointer(bitPattern: UInt($0.windowNumber)) }
    let list = CFArrayCreate(nil, &ids, ids.count, nil)!
    let img = capture(.null, list, 1)!.takeRetainedValue()
    try! NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
}
}
app.run()
