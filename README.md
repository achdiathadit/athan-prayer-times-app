# Athan + Prayer Times App

Widget macOS untuk pengingat adzan sholat 5 waktu di Jakarta, Bogor, Depok, Tangerang, Tangerang Selatan, dan Bekasi. Kartunya menempel di desktop, dan hitung mundurnya bisa dipindah ke menu bar.

*A free macOS desktop widget with prayer times and athan reminders for Greater Jakarta, Indonesia. The interface is in Indonesian.*

![Kartu widget pada enam waktu berbeda](docs/kartu.png)

**[Unduh versi terbaru](https://github.com/achdiathadit/athan-prayer-times-app/releases/latest)** · macOS 15 (Sequoia) atau lebih baru · Apple Silicon dan Intel

## Fitur

- Jadwal Subuh, Dzuhur, Ashar, Maghrib, dan Isya dengan hitung mundur ke waktu berikutnya.
- Saat waktu sholat tiba, kartu naik ke depan, suara berbunyi, dan notifikasi dikirim.
- Bisa memakai rekaman adzan sendiri (MP3, M4A, WAV, atau AIFF).
- Tanggal Hijriah mengikuti kriteria yang dipakai Kemenag dan berganti saat Maghrib.
- Warna kartu mengikuti posisi matahari sepanjang hari.
- Kartu bisa digeser dan ditarik menjadi pendek, memanjang, atau tinggi.
- Saat diminimalkan, menu bar menampilkan teks seperti "Dzuhur 47 menit lagi".

![Bentuk kartu yang berbeda-beda](docs/bentuk.png)

## Cara memasang

1. Unduh file `.dmg` dari [halaman rilis](https://github.com/achdiathadit/athan-prayer-times-app/releases/latest).
2. Buka file itu, lalu tarik **Athan + Prayer Times App** ke folder **Applications**.
3. Buka app dari folder Applications. macOS akan menolaknya pada percobaan pertama. Klik **Done**.
4. Buka **System Settings → Privacy & Security**, gulir ke bawah, lalu klik **Open Anyway** di samping nama app. Masukkan kata sandi Mac kalau diminta.
5. Izinkan notifikasi saat app memintanya.

Langkah 3 dan 4 hanya perlu dilakukan sekali. macOS menolak karena app ini belum dinotarisasi Apple, yang membutuhkan akun developer berbayar. Kalau ragu, kamu bisa memeriksa kodenya di sini dan [membangun app-nya sendiri](#membangun-dari-kode).

App ini tidak muncul di Dock. Cari kartunya di desktop atau ikon bulan di menu bar.

## Cara memakai

| Yang ingin dilakukan | Caranya |
| --- | --- |
| Membuka menu | Klik kanan kartu, atau klik ikon di menu bar |
| Mengganti kota | Menu → **Wilayah** |
| Memakai suara adzan sendiri | Menu → **Pilih audio adzan…**, lalu **Coba suara** |
| Mematikan pengingat satu waktu | Klik waktu sholat itu di kartu. Klik lagi untuk menyalakan |
| Diingatkan lebih awal | Menu → **Ingatkan 10 menit sebelumnya** |
| Memindahkan kartu | Tarik bagian mana pun yang kosong |
| Mengubah ukuran | Tarik sisi atau sudut kartu, atau Menu → **Ukuran** |
| Menyembunyikan kartu | Tombol **−**. Pengingat tetap berjalan |
| Memunculkan kartu lagi | Menu → **Tampilkan kartu**, atau buka app-nya lagi |
| Menyala otomatis | Menu → **Buka saat login** |
| Keluar | Tombol **×**. Pengingat ikut berhenti |

Suara bawaannya berupa bunyi pendek, bukan adzan. Rekaman adzan tidak disertakan di dalam app.

## Kalau ada masalah

**Ikon atau hitung mundur tidak terlihat di menu bar.** Di MacBook dengan notch, ikon bisa tersembunyi kalau menu bar penuh. Tahan **Cmd** lalu tarik ikonnya ke kanan, atau tutup app menu bar lain.

**Notifikasi tidak muncul.** Buka **System Settings → Notifications**, pilih app ini, lalu nyalakan izinnya. Periksa juga mode Focus.

**Tidak ada pengingat saat Mac tidur.** App tidak membangunkan Mac. Kalau Mac bangun kurang dari 5 menit setelah waktu sholat, pengingat tetap muncul.

## Akurasi

- **Jadwal sholat** dihitung di Mac kamu dengan kriteria Kemenag: Subuh -20°, Isya -18°, dan ihtiyat 2 menit. Hasilnya dibandingkan dengan jadwal Kemenag tahun 2026 (lewat [API myQuran](https://api.myquran.com)) untuk keenam kota. Dari 10.950 waktu sholat, selisih terbesarnya 1 menit.
- **Tanggal Hijriah** dihitung dengan kriteria MABIMS (tinggi hilal 3°, elongasi 6,4°). Hasilnya cocok dengan 25 awal bulan di kalender Kemenag 2026 dan 2027. Awal Ramadan, Syawal, dan Zulhijah tetap mengikuti sidang isbat, yang bisa berbeda dengan hitungan app.

App ini proyek pribadi dan bukan produk resmi Kemenag. Untuk ibadah, utamakan jadwal resmi dan adzan di masjid setempat.

## Privasi

App ini tidak terhubung ke internet, tidak meminta lokasi, dan tidak mengumpulkan data. Pengaturan dan audio pilihanmu hanya disimpan di Mac. Karena itu app juga tidak memperbarui diri. Versi baru diunduh dari halaman rilis.

## Menghapus app

Matikan **Buka saat login** dari menu, klik **×**, lalu pindahkan app dari Applications ke Trash. Untuk menghapus pengaturan dan audio juga, jalankan:

```bash
defaults delete io.github.achdiathadit.athan-prayer-times
rm -r ~/Library/Application\ Support/AthanPrayerTimes
```

Perintah kedua hanya diperlukan kalau kamu pernah memilih audio sendiri.

## Membangun dari kode

Butuh macOS 15 dan Xcode. Tidak ada library tambahan.

```bash
git clone https://github.com/achdiathadit/athan-prayer-times-app.git
cd athan-prayer-times-app
./build.sh --install   # memasang ke ~/Applications dan membukanya
```

`./build.sh --dmg` membuat installer, dan `./test.sh` menjalankan semua tes.

Kota didaftarkan di [Sources/PrayerTimes.swift](Sources/PrayerTimes.swift). Saat ini app hanya mendukung WIB, jadi kota di zona waktu lain butuh perubahan tambahan.

Menemukan bug atau jadwal yang meleset? [Buat issue](https://github.com/achdiathadit/athan-prayer-times-app/issues) dan sertakan kota, tanggal, serta versi macOS.

## Lisensi

[MIT](LICENSE). Kamu bebas memakai, mengubah, dan membagikan kodenya selama pemberitahuan hak ciptanya tetap disertakan.
