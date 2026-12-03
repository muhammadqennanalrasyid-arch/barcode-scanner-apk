import 'package:flutter/material.dart';

/// Panduan Penggunaan (meniru /panduan di web): 15 bagian + FAQ 13 soal.
class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key});

  static const _sections = <String, String>{
    '1. Panduan Dasar':
        'Aplikasi ini mencocokkan kode hasil scan (barcode) dengan data Excel/CSV yang diupload. Upload dulu, lalu scan. Hasilnya: COCOK (hijau) atau TIDAK COCOK (merah).',
    '2. Memulai':
        'Buka tab Upload → ketuk area upload → pilih file .xlsx atau .csv dari HP → pilih kolom kunci utama (dan kunci kedua bila perlu) → ketuk "Mulai Scan Data".',
    '3. Alur Lengkap':
        'Upload file → pilih kunci → mulai scan → arahkan kamera ke barcode atau ketik kode manual lalu ketuk Cek → lihat kartu hasil → cek ringkasan di tab Hasil → ekspor bila selesai.',
    '4. Panduan Spasi':
        'Spasi menyisipkan baris kosong di file ekspor. "Mati" berarti tanpa spasi. "Spasi (N)" berarti setiap N data valid disisipkan N baris kosong di ekspor.',
    '5. Contoh Spasi (2)':
        'Dengan Spasi (2): setelah 2 data valid, disisipkan 2 baris kosong, lalu lanjut data berikutnya. Berguna supaya hasil ekspor mudah dibaca per kelompok.',
    '6. Panduan Sesi':
        'Buat Sesi Baru dari data yang sudah diupload — aplikasi memberi kode sesi 6 karakter. Sesi dipakai supaya satu perangkat scan dan perangkat lain memantau.',
    '7. Monitor Sesi':
        'Di tab Sesi, masukkan KODE SESI lalu ketuk Gabung. Monitor hanya melihat progress dan hasil, tidak bisa mengubah data.',
    '8. Komunikasi Sesi':
        'Di v1 APK ini, chat sesi belum tersedia. Koordinasi dengan tim dilakukan di luar aplikasi (mis. WhatsApp).',
    '9. Ekspor & Reset':
        'Di tab Hasil, ketuk "Ekspor Excel" untuk menyimpan .xlsx berisi semua kolom + kolom Status (Sudah Scan / Belum Scan) + baris total KG per kelompok. "Reset" menghapus semua status scan, data tetap ada.',
    '10. Fitur REJECT':
        'Menu Reject mencatat barang reject SPX (per slot 1–8: SMU → TO → Resi) dan SiCepat (Resi langsung). Laporan bisa dibagikan ke WhatsApp atau disalin.',
    '11. Fitur yang Belum Tersedia':
        'Sinkronisasi sesi antar perangkat secara real-time, chat sesi, dan video-call belum tersedia di v1. Sesi hanya tersimpan di perangkat ini.',
    '12. Tips & Trik':
        'Pastikan cahaya cukup saat scan kamera. Bila barcode sulit dibaca kamera, ketik kodenya secara manual. Upload ulang akan menghapus data & hasil scan sebelumnya, jadi ekspor dulu bila perlu.',
    '13. Suara & Voice':
        'COCOK: beep tinggi + getar kuat. Duplikat (kode sudah pernah discan): voice "sudah pernah scan". TIDAK COCOK: voice "salah bang" + bunyi rendah pendek. Semua bisa dimatikan terpisah di Pengaturan.',
    '14. Layar Selalu Hidup':
        'Selama aplikasi dibuka, layar HP tidak mati sendiri (berguna saat menunggu scan). Bisa dimatikan di Pengaturan. Saat aplikasi ditutup/berpindah, layar kembali normal.',
    '15. Data & Privasi':
        'Semua data tersimpan lokal di perangkat. Tidak ada akun, tidak ada login, dan data tidak dikirim ke server mana pun.',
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
        'Pengaturan baris kosong di file ekspor. "Mati" = tanpa spasi. "Spasi (N)" = setiap N data valid disisipkan N baris kosong.',
    'Bagaimana cara membuat / gabung sesi?':
        'Upload data, lalu buka tab Sesi — kode sesi 6 karakter tampil otomatis. Untuk memantau, masukkan kode itu di "Gabung sebagai Monitor". Di v1, sesi hanya ada di perangkat ini.',
    'Apakah data tersimpan bila aplikasi ditutup?':
        'Ya. Data dan hasil scan tersimpan lokal di perangkat dan tetap ada saat aplikasi dibuka lagi.',
    'Bagaimana cara mengekspor hasil?':
        'Buka tab Hasil → ketuk "Ekspor Excel" → pilih lokasi penyimpanan. File berisi kolom Status dan total KG per kelompok.',
    'Kode tidak ditemukan, apa artinya?':
        'Kode tidak ada di kolom kunci data yang diupload. Aplikasi menampilkan "TIDAK COCOK" dan voice "salah bang". Periksa ejaan/spasi kodenya.',
    'Apakah butuh internet?':
        'Tidak. Semua fitur v1 bekerja offline. Internet hanya perlu untuk mengunduh APK-nya.',
    'Bagaimana cara menghapus data?':
        'Di tab Upload, ketuk "Hapus Data". Untuk menghapus status scan saja (data tetap), pakai tombol "Reset" di tab Hasil.',
    'Apakah ada batas jumlah data?':
        'Tidak ada batas jumlah data di aplikasi ini.',
    'Kenapa layar tidak mati saat aplikasi dibuka?':
        'Itu fitur "Layar selalu hidup" supaya layar tidak redup saat menunggu scan. Bisa dimatikan di Pengaturan (ikon gir).',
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
