import 'package:flutter/material.dart';

/// Panduan Penggunaan: 20 bagian + FAQ 20 soal.
/// Isi disesuaikan dengan fitur/label tombol yang BENAR-BENAR ada di APK
/// ini (perintah 16) — fitur yang belum tersedia dinyatakan jujur.
class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key});

  static const _sections = <String, String>{
    '1. Panduan Dasar':
        'Aplikasi ini mencocokkan kode hasil scan (barcode) dengan data Excel/CSV yang diupload. Upload dulu, lalu scan. Hasilnya: COCOK (hijau) atau TIDAK COCOK (merah). Semua data tersimpan lokal di HP — aplikasi ini TIDAK perlu login dan TIDAK perlu internet.',
    '2. Memulai':
        'Buka tab Upload → ketuk area upload → pilih file .xlsx atau .csv dari HP → pilih kolom kunci utama (dan kunci kedua bila perlu) → atur Spasi bila perlu → ketuk "Mulai Scan Data".',
    '3. Alur Lengkap':
        'Upload file → pilih kunci → mulai scan → arahkan kamera ke barcode atau ketik kode manual lalu ketuk Cek → lihat kartu hasil → cek ringkasan di tab Hasil → ekspor bila selesai.',
    '4. Panduan Spasi':
        'Spasi menyisipkan 1 baris kosong di file ekspor setiap N data valid yang sudah discan. "Mati" berarti tanpa baris kosong spasi. "Spasi (N)" berarti setiap N data valid dipisahkan 1 baris kosong, dan baris kosong itu berisi JUMLAH KG dari N data valid itu di kolom KG. Data yang sudah discan tampil di ATAS sesuai urutan scan; data yang belum discan tampil di BAWAH.',
    '5. Contoh Spasi (2)':
        'Dengan Spasi (2): setelah 2 data valid discan, disisipkan 1 baris kosong berisi jumlah KG kedua data itu di kolom KG. Lalu lanjut data berikutnya. Bila di tengah jalan diubah ke Spasi (5), kelompok lama tetap (2 data + 1 baris kosong), kelompok berikutnya dihitung 5 data. Berguna supaya hasil ekspor mudah dibaca per kelompok.',
    '6. Aturan Spasi Opsi B':
        'Bila jumlah data per kelompok diubah SETELAH scan berjalan: kelompok dan pemisah lama TETAP di posisi semula (tidak bergeser). Penghitungan kelompok baru mulai dari baris kosong terakhir yang sudah terbentuk, dan mengikuti pengaturan terbaru. Contoh: tadinya Spasi (2), lalu diubah ke Spasi (5) — kelompok lama yang terbentuk dengan 2 data tetap, kelompok berikutnya dihitung 5 data.',
    '7. Membaca Kelompok & Total KG':
        'Di tab Hasil, data yang sudah discan tampil di ATAS sesuai urutan scan (berlatar hijau), data yang belum discan tampil di BAWAH sesuai urutan file (berlatar merah) — urutan yang sama dipakai di file export. Di tab Hasil ada bagian "Ringkasan kelompok": satu kartu per kelompok berisi nama kelompok, jumlah data, jumlah sudah scan, dan total KG. Ketuk kartu untuk memfilter daftar ke kelompok itu saja (di dalam kelompok yang difilter, aturannya sama: sudah scan di atas, belum scan di bawah). Bila satu kelompok sudah klop (semua datanya sudah discan), 1 baris pemisah berisi total KG kelompok itu muncul di akhir bagian sudah-scan — di daftar Hasil maupun di file export.',
    '8. Panduan Sesi':
        'Buat Sesi Baru dari data yang sudah diupload — aplikasi memberi kode sesi 6 karakter. PENTING: di versi ini sesi HANYA tersimpan di perangkat ini. Sesi antar perangkat secara real-time, monitor jarak jauh, chat, dan video-call BELUM tersedia (ditunda).',
    '9. Monitor Sesi':
        'Di tab Sesi, masukkan KODE SESI lalu ketuk Gabung. Monitor hanya melihat progress dan hasil di perangkat yang sama, tidak bisa mengubah data. Monitor dari perangkat lain belum bisa di versi ini.',
    '10. Komunikasi Sesi':
        'Chat sesi dan video-call belum tersedia di versi ini. Koordinasi dengan tim dilakukan di luar aplikasi (mis. WhatsApp).',
    '11. Ekspor & Reset':
        'Di tab Hasil, ketuk "Ekspor Excel" atau "Ekspor CSV" — file OTOMATIS tersimpan ke dokumen aplikasi (tanpa pilih lokasi) dengan nama bertimestamp, mis. hasil-scan-20261204-045830.xlsx, lalu muncul pop-up berisi nama file + lokasinya dengan tombol "Buka Hasil Export" untuk membuka file. Isi file: semua kolom + kolom Status (Sudah Scan / Belum Scan); data sudah scan di ATAS sesuai urutan scan, tiap kelompok N data valid dipisah 1 baris kosong berisi jumlah KG kelompok; bila satu kelompok sudah klop, ada 1 baris pemisah berisi total KG kelompok itu di akhir bagian sudah-scan; data belum scan di BAWAH dipisah 1 baris kosong, dan setelahnya ada 1 baris kosong berisi jumlah total KG semua data belum scan. Kolom KG di export sama persis dengan data upload (digit dan titik dipertahankan). "Reset" menghapus semua status scan (termasuk batas spasi dan urutan scan yang terbentuk), data tetap ada.',
    '12. Fitur REJECT':
        'Menu Reject mencatat barang reject ANTERAJA (per slot 1–8: SMU → TO → Resi) dan SiCepat (SMU → TO → Resi). Setiap resi mencatat: tanggal, nomor resi, nomor TO, nomor SMU, kurir, alasan, status (sedang diproses / sudah dikembalikan / dikirim ulang / lainnya), petugas, dan catatan. Resi bisa ditambah manual atau lewat Scan Cepat (kamera) langsung ke TO yang sedang dibuka; resi yang sama di TO yang sama ditolak dengan pesan duplikat. Cari resi/TO/SMU/tanggal/kurir dan filter kurir + status di menu Reject. Export reject ke Excel dan CSV mengikuti filter yang aktif; file tersimpan otomatis seperti export hasil scan (pop-up "Buka Hasil Export"); export SiCepat menambahkan kolom "Tanggal Export" di paling kiri, dan setiap export SiCepat tercatat di menu Riwayat supaya bisa dibuka kembali. Laporan bisa dibagikan ke WhatsApp atau disalin.',
    '13. Riwayat Export SiCepat':
        'Di menu SiCepat, ketuk "Riwayat" untuk melihat daftar export yang sudah dilakukan (tanggal export, jumlah baris, nama file). Ketuk satu riwayat untuk membuka kembali isinya persis seperti saat diexport, dan simpan ulang ke .xlsx atau .csv bila perlu.',
    '14. Fitur yang Belum Tersedia':
        'Sinkronisasi sesi antar perangkat secara real-time, monitor jarak jauh, chat sesi, dan video-call belum tersedia di versi ini. Sesi hanya tersimpan di perangkat ini.',
    '15. Tips & Trik':
        'Pastikan cahaya cukup saat scan kamera. Bila barcode sulit dibaca kamera, ketik kodenya secara manual. Upload ulang akan menghapus data & hasil scan sebelumnya, jadi ekspor dulu bila perlu. Periksa data sebelum menyelesaikan proses: pastikan jumlah data, total KG, dan kelompok sudah sesuai di tab Hasil sebelum export atau reset.',
    '16. Suara & Voice':
        'COCOK: beep tinggi + getar kuat. Duplikat (kode sudah pernah discan): voice "sudah pernah scan". TIDAK COCOK: voice "salah bang" + bunyi rendah pendek. Semua bisa dimatikan terpisah di Pengaturan.',
    '17. Layar Selalu Hidup':
        'Selama aplikasi dibuka, layar HP tidak mati sendiri (berguna saat menunggu scan). Bisa dimatikan di Pengaturan. Saat aplikasi ditutup/berpindah, layar kembali normal.',
    '18. Data & Privasi':
        'Semua data tersimpan lokal di perangkat. Tidak ada akun, tidak ada login, dan data tidak dikirim ke server mana pun. Satu-satunya yang butuh internet adalah tombol WhatsApp di menu Reject (membuka WhatsApp untuk mengirim laporan).',
    '19. Pemecahan Masalah':
        'Kamera tidak terbuka: periksa izin Kamera aplikasi di Pengaturan HP, lalu tekan "Mulai Scan" lagi. Upload gagal "custom numFmtId": file Excel dari WPS/ekspor lain kadang formatnya tidak standar — aplikasi sudah membersihkannya otomatis; bila tetap gagal, buka file di Excel lalu simpan ulang sebagai .xlsx baru. File .xls lama tidak didukung — simpan ulang sebagai .xlsx atau .csv. Kode tidak cocok: periksa huruf besar-kecil dan spasi (pencocokan exact). Resi reject duplikat: resi yang sama di TO yang sama tidak disimpan dua kali — periksa apakah resi itu sudah ada di TO tersebut.',
    '20. Peringatan: Periksa Data Sebelum Selesai':
        'Sebelum menekan Reset atau upload ulang, periksa dulu di tab Hasil: jumlah data, jumlah sudah scan, total KG, dan ringkasan tiap kelompok. Reset menghapus semua status scan dan batas spasi yang terbentuk — data tetap ada, tapi progres scan harus diulang dari awal. Upload ulang menghapus data & hasil scan sebelumnya.',
  };

  static const _faq = <String, String>{
    'Format file apa yang didukung?':
        '.xlsx dan .csv. File .xls lama (Excel 97-2003) tidak didukung — simpan ulang sebagai .xlsx atau .csv di Excel/WPS/Spreadsheet.',
    'Bagaimana cara scan?':
        'Dua cara: kamera (ketuk "Mulai Scan", arahkan ke barcode) atau input manual (ketik kode lalu ketuk "Cek").',
    'Apa itu kolom kunci utama & kunci kedua?':
        'Kolom kunci utama adalah kolom yang dicocokkan dengan kode hasil scan (mis. "TO NUMBER"). Kunci kedua opsional (mis. "LT Number"/resi) — bila kode tidak cocok di kunci utama, dicoba di kunci kedua.',
    'Apakah huruf besar-kecil berpengaruh?':
        'Ya. Pencocokan exact: huruf besar-kecil dan spasi ikut dihitung. "TO123" berbeda dengan "to123".',
    'Apa itu Spasi?':
        'Pengaturan baris kosong di file ekspor. "Mati" = tanpa baris kosong spasi. "Spasi (N)" = setiap N data valid yang sudah discan dipisahkan 1 baris kosong; baris kosong itu berisi jumlah KG dari N data itu di kolom KG.',
    'Apa itu aturan Opsi B?':
        'Bila jumlah data per kelompok diubah setelah scan berjalan, kelompok dan pemisah lama tetap di posisi semula. Kelompok baru dihitung mulai dari baris kosong terakhir yang sudah terbentuk, mengikuti pengaturan terbaru.',
    'Apa itu Pilih Group Target?':
        'Dropdown di tab Scan untuk memfokuskan scan ke satu kelompok (mis. satu nomor LT). Counter dan pencocokan hanya berlaku untuk kelompok itu; pilih "Semua Grup" untuk kembali ke semua data.',
    'Bagaimana cara membaca ringkasan kelompok?':
        'Di tab Hasil, tiap kartu kelompok menampilkan nama kelompok, jumlah data, jumlah sudah scan, dan total KG. Ketuk kartu untuk memfilter daftar ke kelompok itu. Kelompok yang sudah klop (semua discan) berlabel "Selesai" dan mendapat baris pemisah.',
    'Bagaimana cara membuat / gabung sesi?':
        'Upload data, lalu buka tab Sesi — kode sesi 6 karakter tampil otomatis. Untuk memantau, masukkan kode itu di "Gabung sebagai Monitor". Di versi ini, sesi hanya ada di perangkat ini; monitor antar perangkat belum tersedia.',
    'Apakah data tersimpan bila aplikasi ditutup?':
        'Ya. Data dan hasil scan tersimpan lokal di perangkat dan tetap ada saat aplikasi dibuka lagi.',
    'Bagaimana cara mengekspor hasil?':
        'Buka tab Hasil → ketuk "Ekspor Excel" atau "Ekspor CSV". File tersimpan OTOMATIS ke dokumen aplikasi tanpa pilih lokasi, lalu muncul pop-up berisi nama file + lokasinya — ketuk "Buka Hasil Export" untuk membuka file, atau "Tutup" bila tidak perlu dibuka sekarang. Isi file: data sudah scan di atas sesuai urutan scan, data belum scan di bawah + jumlah total KG-nya, dan pemisah kelompok yang sudah klop.',
    'Bagaimana cara mengekspor data reject?':
        'Di menu Reject, atur pencarian/filter bila perlu, lalu ketuk "Export Excel" atau "Export CSV". File tersimpan otomatis dan muncul pop-up "Buka Hasil Export" seperti export hasil scan. Kolomnya: Tanggal, Kurir, No SMU, No TO, No Resi, Alasan, Status, Petugas, Catatan. Untuk SiCepat, export menambahkan kolom "Tanggal Export" di paling kiri dan tercatat di Riwayat.',
    'Di mana file hasil export tersimpan?':
        'File export tersimpan otomatis di folder dokumen aplikasi (tanpa perlu memilih lokasi), dengan nama bertimestamp mis. hasil-scan-20261204-045830.xlsx. Setelah export, ketuk "Buka Hasil Export" di pop-up untuk membukanya. Bila pop-up sudah ditutup, export ulang untuk mendapatkan file + pop-up yang baru — file lama tetap tersimpan di dokumen aplikasi.',
    'Di mana riwayat export SiCepat?':
        'Di menu SiCepat, ketuk tombol "Riwayat". Di sana ada daftar export yang sudah dilakukan; ketuk satu riwayat untuk membuka kembali isinya dan simpan ulang bila perlu.',
    'Kode tidak ditemukan, apa artinya?':
        'Kode tidak ada di kolom kunci data yang diupload. Aplikasi menampilkan "TIDAK COCOK" dan voice "salah bang". Periksa ejaan/spasi kodenya. Bila "Pilih Group Target" aktif, kode dari kelompok lain juga TIDAK COCOK.',
    'Kenapa baris di Hasil ada yang hijau dan ada yang merah?':
        'Baris hijau = data sudah discan, tampil di ATAS sesuai urutan scan. Baris merah = data belum discan, tampil di BAWAH sesuai urutan file. Begitu discan, baris berubah hijau dan pindah ke bagian atas.',
    'Apakah butuh internet?':
        'Tidak. Semua fitur versi ini bekerja offline. Internet hanya perlu untuk mengunduh APK-nya dan untuk tombol WhatsApp di menu Reject.',
    'Bagaimana cara menghapus data?':
        'Di tab Upload, ketuk "Hapus Data". Untuk menghapus status scan saja (data tetap), pakai tombol "Reset" di tab Hasil. Untuk menghapus semua data reject, pakai "Hapus Semua Data Reject" di menu Reject (dengan konfirmasi).',
    'Apakah ada batas jumlah data?':
        'Tidak ada batas jumlah data di aplikasi ini.',
    'Kenapa layar tidak mati saat aplikasi dibuka?':
        'Itu fitur "Layar selalu hidup" supaya layar tidak redup saat menunggu scan. Bisa dimatikan di Pengaturan (ikon gir).',
    'Kenapa kamera tidak terbuka?':
        'Periksa izin Kamera aplikasi di Pengaturan HP dan aktifkan, lalu tekan "Mulai Scan" lagi. Bila izin ditolak, aplikasi menampilkan pesan dan kamera tidak bisa dibuka.',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Panduan Penggunaan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Panduan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ..._sections.entries.map(
            (e) => Card(
              child: ExpansionTile(
                title: Text(e.key, style: const TextStyle(fontWeight: FontWeight.bold)),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Text(e.value),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('FAQ — Pertanyaan yang Sering Ditanyakan',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ..._faq.entries.map(
            (e) => Card(
              child: ExpansionTile(
                title: Text(e.key, style: const TextStyle(fontWeight: FontWeight.bold)),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Text(e.value),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
