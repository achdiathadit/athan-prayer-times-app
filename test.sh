#!/bin/zsh
# Menjalankan semua tes. Beberapa jendela uji muncul sebentar di layar.
# Data pembanding jadwal diunduh sekali dari API myQuran ke Tests/kemenag (tahun 2026).
set -e
cd "${0:A:h}"
mkdir -p build Tests/kemenag

unduh() { # nama kota, id
  for m in {1..12}; do
    f="Tests/kemenag/$1-$m.json"
    [[ -s "$f" ]] || curl -fsS --retry 2 -m 20 "https://api.myquran.com/v2/sholat/jadwal/$2/2026/$m" -o "$f"
  done
}
unduh Jakarta 1301; unduh Bogor 1222; unduh Depok 1225
unduh Tangerang 1107; unduh "Tangerang Selatan" 1108; unduh Bekasi 1221

CORE=(Sources/PrayerTimes.swift Sources/Hijri.swift)
UI=($CORE Sources/WidgetModel.swift Sources/CardView.swift)
pids=()
swiftc -O $CORE Tests/jadwal/main.swift -o build/test-jadwal & pids+=($!)
swiftc -O $CORE Tests/hijriah/main.swift -o build/test-hijriah & pids+=($!)
swiftc $UI Tests/interaksi/main.swift -o build/test-interaksi & pids+=($!)
swiftc $UI Tests/snapshot/main.swift -o build/test-snapshot & pids+=($!)
for p in $pids; do wait $p; done

build/test-jadwal
build/test-hijriah
build/test-interaksi build/denyut.png
build/test-snapshot build/kartu.png
build/test-snapshot build/bentuk.png bentuk
echo "Semua tes lolos. Gambar ada di folder build."
