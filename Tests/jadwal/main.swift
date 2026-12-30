import Foundation
// Membandingkan hitungan dengan jadwal Kemenag (Tests/kemenag/<Kota>-<bulan>.json).
var diffs: [String: [Int: Int]] = [:], total = 0, bad = 0
let fmt = DateFormatter(); fmt.timeZone = PrayerCalculator.wib; fmt.locale = Locale(identifier: "en_US_POSIX")
for city in City.all { for m in 1...12 {
    let path = "Tests/kemenag/\(city.name)-\(m).json"
    guard let raw = FileManager.default.contents(atPath: path),
          let j = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
          let data = j["data"] as? [String: Any], let rows = data["jadwal"] as? [[String: String]]
    else { print("TIDAK ADA DATA", path); bad += 1; continue }
    for r in rows {
        fmt.dateFormat = "yyyy-MM-dd HH:mm"
        let t = PrayerCalculator.times(on: fmt.date(from: r["date"]! + " 12:00")!, city: city)
        for p in Prayer.allCases {
            let ref = fmt.date(from: r["date"]! + " " + r[p.rawValue.lowercased()]!)!
            let d = Int((t[p]!.timeIntervalSince(ref) / 60).rounded())
            diffs["\(city.name) \(p.rawValue)", default: [:]][d, default: 0] += 1
            total += 1; if abs(d) > 1 { bad += 1 }
        }
    }
} }
for k in diffs.keys.sorted() { print(k, diffs[k]!.sorted { $0.key < $1.key }.map { "\($0.key)m:\($0.value)" }.joined(separator: " ")) }
print("total \(total), selisih >1 menit: \(bad)")
exit(bad == 0 && total > 0 ? 0 : 1)
