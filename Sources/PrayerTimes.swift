import Foundation

/// Lima waktu sholat wajib, urut dari pagi.
enum Prayer: String, CaseIterable, Identifiable {
    case subuh = "Subuh", dzuhur = "Dzuhur", ashar = "Ashar", maghrib = "Maghrib", isya = "Isya"
    var id: String { rawValue }
}

struct City: Identifiable, Equatable {
    let name: String, lat: Double, lon: Double
    /// Tinggi matahari saat Maghrib, dikalibrasi ke jadwal Kemenag (Bogor lebih rendah: dataran tinggi).
    var sunset = -1.0
    var id: String { name }

    static let all = [
        City(name: "Jakarta", lat: -6.1751, lon: 106.8272),
        City(name: "Bogor", lat: -6.5950, lon: 106.7930, sunset: -2.05),
        City(name: "Depok", lat: -6.3940, lon: 106.8225),
        City(name: "Tangerang", lat: -6.1702, lon: 106.6403),
        City(name: "Tangerang Selatan", lat: -6.3200, lon: 106.7100),
        City(name: "Bekasi", lat: -6.2349, lon: 106.9923),
    ]
}

/// Perhitungan offline dengan kriteria Kemenag RI:
/// Subuh -20°, Isya -18°, Ashar bayangan 1x (Syafi'i), ditambah ihtiyat (pengaman) 2 menit.
enum PrayerCalculator {
    static let wib = TimeZone(identifier: "Asia/Jakarta")!
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = wib
        return c
    }()
    private static let ihtiyat = 2.0
    private static let rad = Double.pi / 180

    static func times(on day: Date, city: City) -> [Prayer: Date] {
        let start = calendar.startOfDay(for: day)

        // Jam matahari mencapai `altitude`; diulang supaya deklinasi dihitung pada jam itu sendiri.
        func hour(guess: Double, side: Double, altitude: (_ declination: Double) -> Double) -> Double {
            var h = guess
            for _ in 0..<4 {
                let sun = solar(at: start.addingTimeInterval(h * 3600))
                let noon = 12 - sun.equationOfTime + 7 - city.lon / 15
                let lat = city.lat * rad, dec = sun.declination
                let cosH = (sin(altitude(dec) * rad) - sin(lat) * sin(dec)) / (cos(lat) * cos(dec))
                h = noon + side * acos(min(1, max(-1, cosH))) / rad / 15
            }
            return h
        }
        func ashar(_ dec: Double) -> Double {
            atan(1 / (1 + tan(abs(city.lat * rad - dec)))) / rad
        }
        let noonSun = solar(at: start.addingTimeInterval(12 * 3600))
        let hours: [Prayer: Double] = [
            .subuh: hour(guess: 4.5, side: -1) { _ in -20 },
            // +1 menit: piringan matahari harus lewat penuh dari titik kulminasi.
            .dzuhur: 12 - noonSun.equationOfTime + 7 - city.lon / 15 + 1.0 / 60,
            .ashar: hour(guess: 15, side: 1, altitude: ashar),
            .maghrib: hour(guess: 18, side: 1) { _ in city.sunset },
            .isya: hour(guess: 19, side: 1) { _ in -18 },
        ]
        return hours.mapValues { start.addingTimeInterval((($0 * 60).rounded(.up) + ihtiyat) * 60) }
    }

    /// Tinggi matahari dalam derajat; negatif berarti di bawah ufuk.
    static func sunAltitude(at date: Date, city: City) -> Double {
        let sun = solar(at: date)
        let utc = date.timeIntervalSince1970.truncatingRemainder(dividingBy: 86400) / 3600
        let angle = (utc + city.lon / 15 + sun.equationOfTime - 12) * 15 * rad
        let lat = city.lat * rad
        return asin(sin(lat) * sin(sun.declination) + cos(lat) * cos(sun.declination) * cos(angle)) / rad
    }

    static func solar(at date: Date) -> (declination: Double, equationOfTime: Double) {
        let d = date.timeIntervalSince1970 / 86400 + 2440587.5 - 2451545
        let g = (357.529 + 0.98560028 * d) * rad
        let q = 280.459 + 0.98564736 * d
        let l = (q + 1.915 * sin(g) + 0.020 * sin(2 * g)) * rad
        let e = (23.439 - 0.00000036 * d) * rad
        let ra = atan2(cos(e) * sin(l), cos(l)) / rad
        var eot = (q - ra).truncatingRemainder(dividingBy: 360)
        if eot > 180 { eot -= 360 } else if eot < -180 { eot += 360 }
        return (asin(sin(e) * sin(l)), eot / 15)
    }
}
