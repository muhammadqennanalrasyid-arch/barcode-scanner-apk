import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

/// Autosave export + pop-up "Buka Hasil Export" (perintah 4 Des 2026).
///
/// Saat user mengetuk Export, file LANGSUNG tersimpan ke direktori
/// dokumen aplikasi tanpa dialog pilih lokasi, lalu muncul pop-up berisi
/// nama file + lokasi tersimpan dengan tombol "Buka Hasil Export"
/// (membuka file dengan aplikasi luar) dan "Tutup".

/// Nama file export autosave bertimestamp, mis.
/// `hasil-scan-20261204-045830.xlsx` (prefix-tanggal-jam.ext).
/// [now] hanya untuk tes; bila null, pakai waktu saat ini.
String autosaveExportFileName(String prefix, String ext, [DateTime? now]) {
  final n = now ?? DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  final stamp =
      '${n.year}${two(n.month)}${two(n.day)}-${two(n.hour)}${two(n.minute)}${two(n.second)}';
  return '$prefix-$stamp.$ext';
}

/// Simpan byte export ke direktori dokumen aplikasi, kembalikan File-nya.
/// [directory] hanya untuk tes (tanpa platform channel); bila null,
/// pakai getApplicationDocumentsDirectory().
Future<File> saveExportToDocuments(
  String fileName,
  Uint8List bytes, {
  Directory? directory,
}) async {
  final dir = directory ?? await getApplicationDocumentsDirectory();
  final file = File('${dir.path}/$fileName');
  await file.writeAsBytes(bytes, flush: true);
  return file;
}

/// Pop-up setelah export tersimpan: nama file + lokasi, tombol
/// "Buka Hasil Export" dan "Tutup". Bila file gagal dibuka aplikasi
/// luar, tampilkan snackbar error.
Future<void> showExportSavedDialog(
  BuildContext context, {
  required String fileName,
  required String filePath,
}) async {
  final open = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Export Tersimpan'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(fileName, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(filePath, style: const TextStyle(fontSize: 12)),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Tutup'),
        ),
        ElevatedButton.icon(
          onPressed: () => Navigator.pop(ctx, true),
          icon: const Icon(Icons.open_in_new),
          label: const Text('Buka Hasil Export'),
        ),
      ],
    ),
  );
  if (open != true) return;
  final result = await OpenFilex.open(filePath);
  if (result.type != ResultType.done && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Tidak bisa membuka file: ${result.message}'),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 3),
      ),
    );
  }
}
