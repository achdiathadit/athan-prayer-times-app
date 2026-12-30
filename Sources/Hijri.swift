import Foundation

/// Kalender Hijriah Indonesia, dihitung offline dengan kriteria MABIMS yang dipakai Kemenag:
/// bulan baru dimulai bila saat matahari terbenam hilal setinggi >= 3° dengan elongasi >= 6,4°.
/// Awal Ramadan, Syawal, dan Zulhijah tetap ditetapkan sidang isbat.
enum Hijri {
    private static let months = ["Muharam", "Safar", "Rabiul Awal", "Rabiul Akhir", "Jumadil Awal", "Jumadil Akhir",
                                 "Rajab", "Syakban", "Ramadan", "Syawal", "Zulkaidah", "Zulhijah"]
    /// Kriteria berlaku untuk seluruh wilayah: hilal tertinggi bisa di barat laut atau di selatan, tergantung musim.
    private static let sites = [
        City(name: "Sabang", lat: 5.89, lon: 95.32),
        City(name: "Bengkulu", lat: -3.80, lon: 102.27),
        City(name: "Pelabuhan Ratu", lat: -7.03, lon: 106.56),
        City(name: "Kupang", lat: -10.18, lon: 123.61),
    ]
    private static let rad = Double.pi / 180

    static func date(for day: Date) -> (day: Int, month: String, year: Int) {
        let cal = PrayerCalculator.calendar, today = cal.startOfDay(for: day)
        var k = Int((today.timeIntervalSince1970 / 86400 + 2440587.5 - 2451550.1) / 29.530588861) + 1
        while monthStart(k) > today { k -= 1 }
        // Lunasi 327 = Muharam 1448 (16 Juni 2026).
        let index = 1447 * 12 + k - 327
        let n = cal.dateComponents([.day], from: monthStart(k), to: today).day! + 1
        return (n, months[index % 12], index / 12 + 1)
    }

    /// Tanggal Masehi untuk hari pertama bulan Hijriah pada lunasi ke-k.
    static func monthStart(_ k: Int) -> Date {
        let cal = PrayerCalculator.calendar
        let conjunction = newMoon(k)
        var day = cal.startOfDay(for: conjunction)
        for _ in 0..<3 {
            let next = cal.date(byAdding: .day, value: 1, to: day)!
            let moons = sites.compactMap { site -> (altitude: Double, elongation: Double)? in
                let sunset = sunset(on: day, at: site)
                return sunset > conjunction ? crescent(at: sunset, from: site) : nil
            }
            if moons.contains(where: { $0.altitude >= 3 }), moons.contains(where: { $0.elongation >= 6.4 }) { return next }
            day = next
        }
        return day
    }

    /// Terbenam sebenarnya (piringan atas matahari di ufuk), tanpa pembulatan dan ihtiyat jadwal sholat.
    private static func sunset(on day: Date, at site: City) -> Date {
        var t = PrayerCalculator.times(on: day, city: site)[.maghrib]!
        for _ in 0..<3 {
            let now = PrayerCalculator.sunAltitude(at: t, city: site)
            let slope = PrayerCalculator.sunAltitude(at: t.addingTimeInterval(60), city: site) - now
            t.addTimeInterval((-0.8333 - now) / slope * 60)
        }
        return t
    }

    /// Waktu ijtimak (Meeus bab 49, suku utama; ketelitian beberapa menit).
    private static func newMoon(_ n: Int) -> Date {
        let k = Double(n), t = k / 1236.85
        let m = (2.5534 + 29.10535670 * k) * rad, mp = (201.5643 + 385.81693528 * k + 0.0107582 * t * t) * rad
        let f = (160.7108 + 390.67050284 * k) * rad
        let jde = 2451550.09766 + 29.530588861 * k + 0.00015437 * t * t
            - 0.40720 * sin(mp) + 0.17241 * sin(m) + 0.01608 * sin(2 * mp) + 0.01039 * sin(2 * f)
            + 0.00739 * sin(mp - m) - 0.00514 * sin(mp + m) + 0.00208 * sin(2 * m)
        return Date(timeIntervalSince1970: (jde - 2440587.5) * 86400 - 70)
    }

    /// Tinggi hilal (toposentris, dengan pembiasan atmosfer) dan jarak sudutnya dari matahari, dalam derajat.
    private static func crescent(at date: Date, from site: City) -> (altitude: Double, elongation: Double) {
        let days = date.timeIntervalSince1970 / 86400 + 2440587.5 - 2451545
        let t = days / 36525
        let l = 218.3165 + 481267.8813 * t
        let d = (297.8502 + 445267.1115 * t) * rad, m = (357.5291 + 35999.0503 * t) * rad
        let mp = (134.9634 + 477198.8676 * t) * rad, f = (93.2721 + 483202.0175 * t) * rad
        let lonTerms = 6.289 * sin(mp) + 1.274 * sin(2 * d - mp) + 0.658 * sin(2 * d) + 0.214 * sin(2 * mp)
            - 0.185 * sin(m) - 0.114 * sin(2 * f) + 0.059 * sin(2 * d - 2 * mp) + 0.057 * sin(2 * d - m - mp)
            + 0.053 * sin(2 * d + mp) + 0.046 * sin(2 * d - m) - 0.041 * sin(m - mp) - 0.035 * sin(d) - 0.030 * sin(m + mp)
        let lon = (l + lonTerms) * rad
        let lat = (5.128 * sin(f) + 0.281 * sin(mp + f) + 0.278 * sin(mp - f) + 0.173 * sin(2 * d - f)
            + 0.055 * sin(2 * d - mp + f) + 0.046 * sin(2 * d - mp - f) + 0.033 * sin(2 * d + f)) * rad
        let parallax = 0.9508 + 0.0518 * cos(mp) + 0.0095 * cos(2 * d - mp) + 0.0078 * cos(2 * d)

        let e = 23.439 * rad
        let dec = asin(sin(lat) * cos(e) + cos(lat) * sin(e) * sin(lon))
        let ra = atan2(sin(lon) * cos(e) - tan(lat) * sin(e), cos(lon))
        let hour = (280.46062 + 360.98564737 * days + site.lon) * rad - ra
        let phi = site.lat * rad
        let alt = asin(sin(phi) * sin(dec) + cos(phi) * cos(dec) * cos(hour))

        let g = (357.529 + 0.98560028 * days) * rad
        let sun = (280.459 + 0.98564736 * days + 1.915 * sin(g) + 0.020 * sin(2 * g)) * rad
        let airless = alt / rad - parallax * cos(alt)
        let refraction = airless > -1 ? 1.02 / tan((airless + 10.3 / (airless + 5.11)) * rad) / 60 : 0
        return (airless + refraction, acos(cos(lat) * cos(lon - sun)) / rad)
    }
}
