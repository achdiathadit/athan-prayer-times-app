import SwiftUI

/// Warna langit mengikuti posisi matahari yang sebenarnya saat ini.
struct Sky {
    let top: Color, bottom: Color

    static func at(altitude: Double, morning: Bool) -> Sky {
        switch altitude {
        case ..<(-18): Sky(top: rgb(0x0A1230), bottom: rgb(0x23305E))
        case ..<6: morning ? Sky(top: rgb(0x25306B), bottom: rgb(0xB8697F))
                           : Sky(top: rgb(0x35265F), bottom: rgb(0xC9603A))
        case ..<35: morning ? Sky(top: rgb(0x245C8F), bottom: rgb(0x7E9DB0))
                            : Sky(top: rgb(0x2C557F), bottom: rgb(0xB98548))
        default: Sky(top: rgb(0x14508A), bottom: rgb(0x3F88AE))
        }
    }
    static let glow = rgb(0xFFDDA6)
    private static func rgb(_ v: Int) -> Color {
        Color(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255)
    }
}

/// Kaca buram bawaan macOS yang memburamkan wallpaper di belakang jendela.
struct Frost: NSViewRepresentable {
    /// Sama dengan sudut jendela macOS 15 (hasil ukur jendela asli).
    static let radius: CGFloat = 10
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .hudWindow
        v.blendingMode = .behindWindow
        v.state = .active
        v.appearance = NSAppearance(named: .vibrantDark)
        let r = Self.radius
        let mask = NSImage(size: NSSize(width: r * 2 + 1, height: r * 2 + 1), flipped: false) { rect in
            NSBezierPath(roundedRect: rect, xRadius: r, yRadius: r).fill()
            return true
        }
        mask.capInsets = NSEdgeInsets(top: r, left: r, bottom: r, right: r)
        mask.resizingMode = .stretch
        v.maskImage = mask
        return v
    }
    func updateNSView(_ v: NSVisualEffectView, context: Context) {}
}

/// Susunan kartu dipilih dari dimensinya. Ukuran huruf tidak pernah berubah.
enum CardLayout {
    case strip   // pendek & panjang: judul di kiri, jadwal di kanan
    case classic // judul, lintasan matahari, lima kolom
    case list    // tinggi: jadwal menjadi daftar ke bawah

    static let standard = CGSize(width: 348, height: 268)
    static let presets: [(String, CGSize)] = [
        ("Standar", standard),
        ("Ringkas", CGSize(width: 300, height: 180)),
        ("Memanjang", CGSize(width: 680, height: 116)),
        ("Tinggi", CGSize(width: 300, height: 460)),
    ]
    private static let classicMinHeight: CGFloat = 180

    static func of(_ s: CGSize) -> CardLayout {
        if s.height < classicMinHeight { return .strip }
        return s.height >= 400 && s.height > s.width * 0.9 ? .list : .classic
    }

    /// Batas bawah dijaga supaya teks tidak terpotong; bentuk pendek butuh lebar yang cukup.
    static func clamp(_ s: CGSize) -> CGSize {
        let width = min(max(s.width, 300), 1600)
        let minHeight = width >= 664 ? 116 : classicMinHeight
        return CGSize(width: width.rounded(), height: min(max(s.height, minHeight), 1200).rounded())
    }

    /// Tinggi area di bawah garis ufuk, tempat jadwal berada.
    func ground(height: CGFloat) -> CGFloat {
        switch self {
        case .strip: 34
        case .classic: min(92, max(74, height - 164))
        case .list: 5 * 34 + 46
        }
    }

    /// Seberapa dalam lintasan turun di bawah ufuk tanpa menyentuh teks jadwal.
    func dip(height: CGFloat) -> CGFloat { min(24, ground(height: height) - 68) }
}

struct CardView: View {
    /// Batas bawah teks judul; lintasan matahari hanya memakai ruang di bawahnya.
    private static let headerBottom: CGFloat = 104

    @ObservedObject var model: WidgetModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let size = model.size
        let layout = CardLayout.of(size)
        let horizon = size.height - layout.ground(height: size.height)
        let altitude = PrayerCalculator.sunAltitude(at: model.now, city: model.city)
        let morning = PrayerCalculator.calendar.component(.hour, from: model.now) < 12
        let sky = Sky.at(altitude: altitude, morning: morning)
        let shape = RoundedRectangle(cornerRadius: Frost.radius, style: .circular)

        ZStack(alignment: .topLeading) {
            ZStack(alignment: .bottom) {
                Frost()
                LinearGradient(colors: [sky.top.opacity(0.62), sky.bottom.opacity(0.55)],
                               startPoint: .top, endPoint: UnitPoint(x: 0.5, y: horizon / size.height))
                Color.black.opacity(0.34).frame(height: layout == .strip ? size.height : size.height - horizon)
                    .opacity(layout == .strip ? 0.5 : 1)
            }
            .contentShape(Rectangle())
            .gesture(WindowDragGesture())
            .allowsWindowActivationEvents(true)
            .accessibilityHidden(true)

            if layout != .strip {
                // Lengkungan ikut memanjang dan meninggi, tetapi hilang bila ruangnya terlalu sempit.
                let rise = min(horizon - Self.headerBottom - 8, size.width * 0.3)
                if rise >= 16 {
                    SunPath(now: model.now, city: model.city, times: model.today, next: shown,
                            horizon: horizon, rise: rise, dip: layout.dip(height: size.height))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }

            switch layout {
            case .strip:
                HStack(spacing: 20) {
                    header.frame(width: 264)
                    Rectangle().fill(.white.opacity(0.22)).frame(width: 1).padding(.vertical, 6)
                    columns.padding(.top, 14) // mengimbangi baris lonceng yang biasanya kosong
                }
                .padding(.leading, 20).padding(.trailing, 76)
                .frame(maxHeight: .infinity)
            case .classic:
                header.padding(.horizontal, 20).padding(.top, 14)
                columns.padding(.horizontal, 8)
                    .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 9)
            case .list:
                header.padding(.horizontal, 20).padding(.top, 14)
                rows.padding(.horizontal, 10)
                    .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 14)
            }

            HStack(spacing: 6) {
                WindowButton(symbol: "minus", help: "Minimalkan. Hitung mundur pindah ke menu bar.",
                             label: "Minimalkan ke menu bar") { model.minimized = true }
                WindowButton(symbol: "xmark", help: "Keluar. Pengingat berhenti sampai app dibuka lagi.",
                             label: "Keluar dari app") { model.onQuit?() }
            }
                .padding(.top, 14).padding(.trailing, layout == .strip ? 14 : 20)
                .frame(maxWidth: .infinity, alignment: .topTrailing)
            ResizeEdges(model: model)
        }
        .frame(width: size.width, height: size.height)
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.1), .white.opacity(0.2)],
                                              startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .phaseAnimator([false, true, false], trigger: model.attention) { card, lit in
            card
                .overlay { shape.strokeBorder(Sky.glow, lineWidth: 3).opacity(lit ? 1 : 0).allowsHitTesting(false) }
                .scaleEffect(lit && !reduceMotion ? 0.94 : 1)
        } animation: { lit in lit ? .easeOut(duration: 0.18) : .spring(duration: 0.7, bounce: 0.45) }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.4), value: model.ringing)
    }

    private var shown: Prayer { model.ringing ?? model.next.prayer }

    private var header: some View {
        let strip = CardLayout.of(model.size) == .strip
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(model.city.name).fontWeight(.semibold).layoutPriority(1)
                Spacer(minLength: 8)
                ViewThatFits(in: .horizontal) {
                    Text(Format.date(model.now))
                    Text(Format.shortDate(model.now))
                }
                .opacity(0.85)
            }
            .font(.system(size: 12))
            .lineLimit(1)
            .padding(.trailing, strip ? 0 : 60) // ruang untuk tombol − dan ×
            .frame(height: 22)

            HStack(alignment: .firstTextBaseline) {
                Text(shown.rawValue)
                Spacer(minLength: 8)
                Text(Format.time(model.ringing.flatMap { model.today[$0] } ?? model.next.date))
                    .monospacedDigit()
            }
            .font(.system(size: 28, weight: .semibold))
            .lineLimit(1)
            .padding(.top, strip ? 0 : 7)

            HStack {
                if model.ringing != nil {
                    Text("Sudah masuk waktu sholat").foregroundStyle(Sky.glow)
                    Spacer(minLength: 8)
                    Button(model.soundPlaying ? "Hentikan" : "Tutup") { model.dismiss() }
                        .buttonStyle(GlassButton())
                } else {
                    Text(Format.remaining(model.next.date.timeIntervalSince(model.now))).monospacedDigit()
                        .layoutPriority(1)
                    Spacer(minLength: 8)
                    let h = model.hijri
                    ViewThatFits(in: .horizontal) {
                        Text("\(h.day) \(h.month) \(String(h.year)) H")
                        Text("\(h.day) \(h.month)")
                    }
                    .font(.system(size: 12))
                    .opacity(0.85)
                }
            }
            .font(.system(size: 13, weight: .medium))
            .lineLimit(1)
            .frame(height: 26)
        }
        .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
    }

    private var columns: some View { HStack(spacing: 0) { cells(asRow: false) } }
    private var rows: some View { VStack(spacing: 0) { cells(asRow: true) } }

    private func cells(asRow: Bool) -> some View {
        ForEach(Prayer.allCases) { p in
            // Setelah Isya, kolom Subuh menampilkan jadwal besok, sama dengan judul kartu.
            let date = p == model.next.prayer ? model.next.date : model.today[p]
            PrayerCell(prayer: p, time: date.map(Format.time) ?? "", isNext: p == shown,
                       isMuted: model.muted.contains(p), asRow: asRow) { model.toggleMute(p) }
        }
    }
}

private struct PrayerCell: View {
    let prayer: Prayer, time: String, isNext: Bool, isMuted: Bool, asRow: Bool
    let toggle: () -> Void
    @State private var hovering = false

    var body: some View {
        let weight: Font.Weight = isNext ? .semibold : .regular
        let bell = Image(systemName: isMuted ? "bell.slash.fill" : "bell.fill")
            .font(.system(size: 9))
            .opacity(isMuted ? 0.9 : hovering ? 0.75 : 0)
            .frame(width: 14, height: 11)
        Button(action: toggle) {
            Group {
                if asRow {
                    HStack(spacing: 8) {
                        Text(prayer.rawValue).font(.system(size: 13, weight: weight))
                        bell
                        Spacer()
                        Text(time).font(.system(size: 15, weight: weight)).monospacedDigit()
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 34)
                } else {
                    VStack(spacing: 3) {
                        Text(prayer.rawValue).font(.system(size: 11, weight: weight))
                        Text(time).font(.system(size: 15, weight: weight)).monospacedDigit()
                        bell
                    }
                    .frame(maxWidth: .infinity, minHeight: 56)
                }
            }
            .lineLimit(1)
            .foregroundStyle(isNext ? Sky.glow : .white.opacity(0.88))
            .background(.white.opacity(hovering ? 0.12 : 0), in: .rect(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(isMuted ? "Nyalakan pengingat \(prayer.rawValue)" : "Matikan pengingat \(prayer.rawValue)")
        .accessibilityLabel("\(prayer.rawValue), pukul \(time)")
        .accessibilityValue(isMuted ? "Pengingat mati" : "Pengingat aktif")
    }
}

private struct WindowButton: View {
    let symbol: String, help: String, label: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .bold))
                .frame(width: 22, height: 22)
                .background(.white.opacity(hovering ? 0.36 : 0.18), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(help)
        .accessibilityLabel(label)
    }
}

/// Keempat sisi dan sudut bisa ditarik; sisi seberangnya diam.
struct ResizeEdges: View {
    /// Bisa diganti oleh tes interaksi.
    @MainActor static var pointer: () -> CGPoint = { NSEvent.mouseLocation }
    let model: WidgetModel

    private static let edges: [(x: Int, y: Int, position: FrameResizePosition)] = [
        (0, -1, .top), (0, 1, .bottom), (-1, 0, .leading), (1, 0, .trailing),
        (-1, -1, .topLeading), (1, -1, .topTrailing), (-1, 1, .bottomLeading), (1, 1, .bottomTrailing),
    ]

    var body: some View {
        ZStack {
            ForEach(Self.edges.indices, id: \.self) { i in
                let e = Self.edges[i]
                Handle(model: model, x: e.x, y: e.y, position: e.position)
                    .frame(maxWidth: .infinity, maxHeight: .infinity,
                           alignment: Alignment(horizontal: e.x < 0 ? .leading : e.x > 0 ? .trailing : .center,
                                                vertical: e.y < 0 ? .top : e.y > 0 ? .bottom : .center))
            }
        }
    }

    private struct Handle: View {
        let model: WidgetModel, x: Int, y: Int, position: FrameResizePosition
        @State private var start: (mouse: CGPoint, size: CGSize)?

        var body: some View {
            let corner = x != 0 && y != 0
            Color.clear
            .frame(width: corner ? 22 : x != 0 ? 6 : nil, height: corner ? 22 : y != 0 ? 6 : nil)
            .contentShape(Rectangle())
            .pointerStyle(.frameResize(position: position))
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .global)
                .onChanged { _ in
                    // Posisi kursor di layar, karena jendelanya sendiri ikut berubah saat ditarik.
                    let mouse = ResizeEdges.pointer()
                    guard let from = start else { start = (mouse, model.size); return }
                    model.resize(to: CGSize(width: from.size.width + CGFloat(x) * (mouse.x - from.mouse.x),
                                            height: from.size.height + CGFloat(y) * (from.mouse.y - mouse.y)),
                                 keepRight: x < 0, keepBottom: y < 0)
                }
                .onEnded { _ in start = nil })
            .accessibilityHidden(true) // alternatifnya: menu Ukuran
        }
    }
}

private struct GlassButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .padding(.horizontal, 14).frame(height: 26)
            .background(.white.opacity(configuration.isPressed ? 0.38 : 0.22), in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 0.5))
            .contentShape(Capsule())
    }
}

/// `rise`: tinggi lengkungan saat matahari tepat di atas kepala.
/// Lintasan matahari hari ini dari 00.00 sampai 24.00: titik sholat duduk di ketinggian matahari sebenarnya.
private struct SunPath: View {
    let now: Date, city: City, times: [Prayer: Date], next: Prayer, horizon: CGFloat, rise: CGFloat, dip: CGFloat

    var body: some View {
        Canvas { ctx, size in
            let start = PrayerCalculator.calendar.startOfDay(for: now)
            func point(_ d: Date) -> CGPoint {
                let alt = PrayerCalculator.sunAltitude(at: d, city: city)
                return CGPoint(x: d.timeIntervalSince(start) / 86400 * size.width,
                               y: horizon - alt / 90 * (alt > 0 ? rise : dip))
            }
            func dot(_ c: CGPoint, _ r: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            }
            var curve = Path()
            for i in 0...144 {
                let p = point(start.addingTimeInterval(Double(i) * 600))
                if i == 0 { curve.move(to: p) } else { curve.addLine(to: p) }
            }
            var above = ctx
            above.clip(to: Path(CGRect(x: 0, y: 0, width: size.width, height: horizon)))
            above.stroke(curve, with: .color(.white.opacity(0.55)), lineWidth: 1.25)
            var below = ctx
            below.clip(to: Path(CGRect(x: 0, y: horizon, width: size.width, height: size.height - horizon)))
            below.stroke(curve, with: .color(.white.opacity(0.2)), lineWidth: 1)
            ctx.fill(Path(CGRect(x: 0, y: horizon, width: size.width, height: 0.75)), with: .color(.white.opacity(0.35)))

            for (p, t) in times {
                ctx.fill(dot(point(t), p == next ? 3.2 : 2.4), with: .color(p == next ? Sky.glow : .white))
            }
            let sun = point(now)
            if sun.y < horizon {
                var glow = ctx
                glow.addFilter(.blur(radius: 9))
                glow.fill(dot(sun, 13), with: .color(Sky.glow.opacity(0.75)))
                ctx.fill(dot(sun, 6.5), with: .color(Sky.glow))
            } else {
                ctx.stroke(dot(sun, 5), with: .color(Sky.glow.opacity(0.9)), lineWidth: 1.5)
            }
        }
    }
}
