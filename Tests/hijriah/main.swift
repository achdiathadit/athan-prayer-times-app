import Foundation
// Awal bulan menurut Kalender Hijriah Kemenag 2026 & 2027 (dirangkum detikHikmah, Katadata, Mamikos). Lunasi 322 = Syakban 1447.
let ref = ["2026-01-20", "2026-02-19", "2026-03-21", "2026-04-19", "2026-05-18", "2026-06-16", "2026-07-16", "2026-08-14",
           "2026-09-13", "2026-10-12", "2026-11-11", "2026-12-10", "2027-01-09", "2027-02-08", "2027-03-10", "2027-04-08",
           "2027-05-08", "2027-06-06", "2027-07-06", "2027-08-04", "2027-09-02", "2027-10-02", "2027-10-31", "2027-11-30", "2027-12-29"]
let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = PrayerCalculator.wib
var bad = 0
for (i, r) in ref.enumerated() {
    let got = f.string(from: Hijri.monthStart(322 + i)), h = Hijri.date(for: f.date(from: r)!)
    if got != r || h.day != 1 { bad += 1; print("BEDA", h, "hitungan", got, "Kemenag", r) }
}
// Tidak boleh ada bulan selain 29/30 hari sampai 2060.
for k in 322..<750 {
    let n = Int((Hijri.monthStart(k + 1).timeIntervalSince(Hijri.monthStart(k)) / 86400).rounded())
    if n != 29 && n != 30 { bad += 1; print("panjang bulan", k, n) }
}
print(Hijri.date(for: f.date(from: "2026-12-29")!), "| tidak cocok:", bad)
exit(bad == 0 ? 0 : 1)
