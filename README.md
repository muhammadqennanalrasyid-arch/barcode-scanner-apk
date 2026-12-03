# ADEK HARIANTO — Barcode Scanner (APK Android)

APK Android untuk aplikasi Barcode Scanner **ADEK HARIANTO** (nama internal
Base44: **ScanFlow**, https://scan-to.base44.app). Dibangun ulang dengan
Flutter supaya bisa diinstall langsung di HP Android — tanpa perlu membuka
browser, tanpa login.

## Unduh APK

Buka halaman **Releases** repo ini dan unduh `app-release.apk` dari release
terbaru (atau langsung: `.../releases/latest/download/app-release.apk`).
Install di HP Android (izinkan "Install dari sumber tidak dikenal" bila
diminta). APK release ini ditandatangani dengan debug key (v1).

## Fitur v1

- **Upload Data** — pilih file `.xlsx` / `.csv` dari HP. Baris pertama =
  nama kolom. Pilih kolom kunci utama (mis. `TO NUMBER`) dan kunci kedua
  opsional (mis. `LT Number` / resi). Pratinjau data sebelum mulai.
  File `.xls` lama (Excel 97–2003) tidak didukung — simpan ulang sebagai
  `.xlsx`/`.csv`. Upload ulang menghapus data & hasil scan sebelumnya.
- **Scan** — kamera barcode (bingkai sudut kuning) + input manual.
  Kartu besar hijau **COCOK** / merah **TIDAK COCOK** + detail lengkap
  baris. Pencocokan exact, case-sensitive, spasi ikut dihitung.
  Duplikat ditandai "Sudah pernah scan". Penghitung "x dari y data".
- **Suara & Voice (Bahasa Indonesia)** — COCOK: beep tinggi (1568 Hz,
  150 ms) + getar kuat. Duplikat: voice TTS **"sudah pernah scan"**.
  TIDAK COCOK: voice TTS **"salah bang"** + bunyi rendah & pendek
  (311 Hz, 90 ms) + getar ringan. Beep dibuat sendiri dari nada sinus
  (file WAV di `assets/sounds/`); voice memakai Android TextToSpeech
  locale `id-ID`, tanpa file audio eksternal / rekaman. Voice tidak
  bertumpuk: ucapan sebelumnya dibatalkan dulu, dan tidak menghalangi
  scan berikutnya.
- **Hasil** — Progress Scan, Total Data, Total Berat (KG), Sudah/Belum
  Scan, Scan Terbaru; filter Semua/Sudah/Belum + pencarian; ekspor
  Excel (kolom Status + baris total KG per kelompok + spasi); Reset.
- **Sesi Bersama** — buat sesi (kode 6 karakter) atau gabung sebagai
  Monitor. v1: sesi hanya tersimpan di perangkat ini (tanpa sinkronisasi
  antar perangkat, tanpa chat).
- **Menu REJECT** — SPX (8 slot: hierarki Trip → SMU → TO → Resi, edit/
  hapus tiap tingkat, Tambah SMU/TO/Resi, Scan Cepat, share laporan ke
  WhatsApp, Copy laporan) dan SiCepat (form sederhana + Scan resi).
  Statistik hari ini & per slot.
- **Panduan** — 15 bagian panduan + FAQ 13 pertanyaan.
- **Layar selalu hidup** — layar HP tidak mati/redup sendiri selama
  aplikasi dibuka (FLAG_KEEP_SCREEN_ON via `wakelock_plus`); otomatis
  dilepas saat aplikasi ditutup/berpindah.
- **Pengaturan** — saklar terpisah: Voice, Bunyi Beep, Getar, Layar
  selalu hidup.
- **Data lokal** — semua data tersimpan di perangkat. Tidak perlu login,
  tidak butuh internet (kecuali mengunduh APK).

## Batasan v1 (jujur)

- Sesi Bersama real-time antar perangkat + chat sesi **belum ada** —
  sesi hanya di perangkat ini.
- Scan kamera belum diuji di HP fisik (baru diverifikasi lewat build
  CI + unit test); uji di HP sebelum dipakai operasional.
- File `.xls` lama tidak didukung (lihat di atas).
- APK release ditandatangani debug key; untuk distribusi Play Store
  perlu signing key sendiri.

## File contoh

- `assets/contoh-data.xlsx` / `assets/contoh-data.csv` — contoh data
  (kolom TO NUMBER, LT Number, Nama, Alamat, KG, kelompok) untuk
  mencoba upload & scan. Kode contoh: `TO202609277485A`.

## Build sendiri

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --release
# hasil: build/app/outputs/flutter-apk/app-release.apk
```

Build otomatis: setiap push ke `main` menjalankan
`.github/workflows/build-apk.yml` → APK diupload sebagai artifact dan
dipublikasikan sebagai GitHub Release.

## Teknologi

Flutter 3.35.7 · Dart 3.9 · `file_picker` `excel` `csv`
`mobile_scanner` `shared_preferences` `path_provider` `audioplayers`
`flutter_tts` `wakelock_plus` `url_launcher` `provider`
