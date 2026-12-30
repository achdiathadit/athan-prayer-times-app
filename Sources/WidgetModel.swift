import AVFoundation
import SwiftUI
import UserNotifications

@MainActor
final class WidgetModel: ObservableObject {
    /// Pergeseran jam untuk uji coba: jalankan dengan ADZAN_NOW="2026-12-29 17:59:50".
    nonisolated static let testOffset: TimeInterval = {
        guard let raw = ProcessInfo.processInfo.environment["ADZAN_NOW"] else { return 0 }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = PrayerCalculator.wib
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f.date(from: raw)?.timeIntervalSinceNow ?? 0
    }()
    static let adzanFile = FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("AthanPrayerTimes/adzan-audio")

    @Published private(set) var now: Date
    private let offset: TimeInterval
    @Published private(set) var today: [Prayer: Date] = [:]
    @Published private(set) var next: (prayer: Prayer, date: Date) = (.subuh, .distantFuture)
    @Published private(set) var ringing: Prayer?
    /// Berganti saat Maghrib, karena hari Hijriah dimulai ketika matahari terbenam.
    @Published private(set) var hijri: (day: Int, month: String, year: Int) = (1, "", 0)
    @Published private(set) var soundPlaying = false
    @Published private(set) var notificationsDenied = false
    @Published var city: City { didSet { defaults.set(city.name, forKey: "city"); recompute() } }
    @Published var muted: Set<Prayer> { didSet { defaults.set(muted.map(\.rawValue), forKey: "muted"); reschedule() } }
    @Published var soundOn: Bool { didSet { defaults.set(soundOn, forKey: "soundOn"); if !soundOn { stopSound() } } }
    @Published var earlyReminder: Bool { didSet { defaults.set(earlyReminder, forKey: "early"); reschedule() } }

    @Published private(set) var size: CGSize
    /// Bertambah setiap kali kartu dipanggil, supaya kartu berdenyut dan mudah ditemukan.
    @Published private(set) var attention = 0
    /// Sisi yang harus diam saat ukuran berubah: kanan? bawah?
    var onSizeChange: ((_ keepRight: Bool, _ keepBottom: Bool) -> Void)?
    var onQuit: (() -> Void)?
    var onMinimizedChange: (() -> Void)?
    var onTick: (() -> Void)?
    /// Kartu disembunyikan; hitung mundurnya pindah ke menu bar.
    @Published var minimized: Bool {
        didSet { defaults.set(minimized, forKey: "minimized"); onMinimizedChange?() }
    }

    /// Teks menu bar, misalnya "Dzuhur 58 menit lagi".
    var menuBarText: String {
        if let ringing { return "Waktunya \(ringing.rawValue)" }
        return "\(next.prayer.rawValue) \(Format.remaining(next.date.timeIntervalSince(now)))"
    }

    var onRingingChange: ((Bool) -> Void)?
    private let defaults = UserDefaults.standard
    private var timer: Timer?
    private var player: AVAudioPlayer?
    private var ringEnds = Date.distantPast
    private var scheduling: Task<Void, Never>?

    init(offset: TimeInterval = testOffset) {
        self.offset = offset
        now = Date().addingTimeInterval(offset)
        let saved = defaults.string(forKey: "city")
        city = City.all.first { $0.name == saved } ?? City.all[0]
        muted = Set((defaults.stringArray(forKey: "muted") ?? []).compactMap(Prayer.init))
        soundOn = defaults.object(forKey: "soundOn") as? Bool ?? true
        earlyReminder = defaults.bool(forKey: "early")
        minimized = defaults.bool(forKey: "minimized")
        let w = defaults.double(forKey: "width"), h = defaults.double(forKey: "height")
        size = w > 0 && h > 0 ? CardLayout.clamp(CGSize(width: w, height: h)) : CardLayout.standard
        recompute()
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        t.tolerance = 0.1
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func tick() {
        let previous = now
        now = Date().addingTimeInterval(offset)
        if soundPlaying, player?.isPlaying != true { soundPlaying = false }

        // Bila Mac baru bangun dari tidur, adzan yang lewat kurang dari 5 menit tetap diingatkan.
        if let due = Prayer.allCases.first(where: { p in
            guard let t = today[p] else { return false }
            return previous < t && t <= now && now.timeIntervalSince(t) < 300 && !muted.contains(p)
        }) { ring(due) }
        if ringing != nil, now >= ringEnds { dismiss() }

        if now >= next.date || now < previous || !PrayerCalculator.calendar.isDate(now, inSameDayAs: previous) {
            recompute()
        }
        onTick?()
    }

    private func recompute() {
        today = PrayerCalculator.times(on: now, city: city)
        hijri = Hijri.date(for: now >= today[.maghrib]! ? now.addingTimeInterval(86400) : now)
        if let p = Prayer.allCases.first(where: { today[$0]! > now }) {
            next = (p, today[p]!)
        } else {
            let tomorrow = PrayerCalculator.calendar.date(byAdding: .day, value: 1, to: now)!
            next = (.subuh, PrayerCalculator.times(on: tomorrow, city: city)[.subuh]!)
        }
        reschedule()
    }

    func resize(to wanted: CGSize, keepRight: Bool = false, keepBottom: Bool = false) {
        let new = CardLayout.clamp(wanted)
        guard new != size else { return }
        size = new
        defaults.set(Double(new.width), forKey: "width")
        defaults.set(Double(new.height), forKey: "height")
        onSizeChange?(keepRight, keepBottom)
    }

    func callAttention() { attention += 1 }

    // MARK: Adzan

    private func ring(_ prayer: Prayer) {
        ringing = prayer
        ringEnds = now.addingTimeInterval(600)
        if soundOn { playSound() }
        onRingingChange?(true)
    }

    func dismiss() {
        stopSound()
        ringing = nil
        onRingingChange?(false)
    }

    func playSound() {
        let custom = try? AVAudioPlayer(contentsOf: Self.adzanFile)
        player = custom ?? (try? AVAudioPlayer(contentsOf: URL(fileURLWithPath: "/System/Library/Sounds/Glass.aiff")))
        if custom == nil { player?.numberOfLoops = 2 }
        soundPlaying = player?.play() ?? false
    }

    func stopSound() {
        player?.stop()
        soundPlaying = false
    }

    func toggleMute(_ p: Prayer) {
        if muted.contains(p) { muted.remove(p) } else { muted.insert(p) }
    }

    func useAdzan(from url: URL) throws {
        _ = try AVAudioPlayer(contentsOf: url) // tolak berkas yang tidak bisa diputar
        let fm = FileManager.default
        try fm.createDirectory(at: Self.adzanFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try Data(contentsOf: url)
        try data.write(to: Self.adzanFile, options: .atomic)
    }

    // MARK: Notifikasi

    func requestNotifications() {
        guard offset == 0 else { return }
        Task {
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
            await refreshPermission()
            reschedule()
        }
    }

    func refreshPermission() async {
        notificationsDenied = await UNUserNotificationCenter.current().notificationSettings()
            .authorizationStatus == .denied
    }

    /// Menitipkan notifikasi 6 hari ke depan ke macOS (batas sistem 64 buah).
    private func reschedule() {
        guard offset == 0 else { return }
        scheduling?.cancel()
        let (city, muted, early, start) = (city, muted, earlyReminder, now)
        scheduling = Task {
            let center = UNUserNotificationCenter.current()
            center.removeAllPendingNotificationRequests()
            for offset in 0..<6 {
                let day = PrayerCalculator.calendar.date(byAdding: .day, value: offset, to: start)!
                for (prayer, date) in PrayerCalculator.times(on: day, city: city) where !muted.contains(prayer) {
                    var items = [(date, "Waktunya \(prayer.rawValue)", "Pukul \(Format.time(date)) untuk \(city.name) dan sekitarnya", false)]
                    if early {
                        items.append((date.addingTimeInterval(-600), "10 menit lagi \(prayer.rawValue)", "Adzan pukul \(Format.time(date))", true))
                    }
                    for (when, title, body, sound) in items where when > start {
                        if Task.isCancelled { return }
                        let content = UNMutableNotificationContent()
                        content.title = title
                        content.body = body
                        // Suara adzan diputar oleh app sendiri, jadi notifikasinya senyap.
                        content.sound = sound ? .default : nil
                        var parts = PrayerCalculator.calendar.dateComponents([.year, .month, .day, .hour, .minute], from: when)
                        parts.timeZone = PrayerCalculator.wib
                        let id = "\(Int(when.timeIntervalSince1970))"
                        try? await center.add(.init(identifier: id, content: content,
                                                    trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
                    }
                }
            }
        }
    }
}

enum Format {
    private static func make(_ pattern: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "id_ID")
        f.timeZone = PrayerCalculator.wib
        f.dateFormat = pattern
        return f
    }
    private static let timeF = make("HH.mm"), dateF = make("EEEE, d MMMM"), shortDateF = make("EEE, d MMM")
    static func time(_ d: Date) -> String { timeF.string(from: d) }
    static func date(_ d: Date) -> String { dateF.string(from: d) }
    static func shortDate(_ d: Date) -> String { shortDateF.string(from: d) }
    static func remaining(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds.rounded(.up)))
        if s < 60 { return "\(s) detik lagi" }
        let m = (s + 59) / 60
        if m < 60 { return "\(m) menit lagi" }
        return m % 60 == 0 ? "\(m / 60) jam lagi" : "\(m / 60) jam \(m % 60) menit lagi"
    }
}
