import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../excel_io.dart';
import '../main.dart';
import '../models.dart';
import '../store.dart';

/// Tab Upload: pilih file Excel/CSV, pilih kolom kunci, pratinjau, mulai scan.
class UploadScreen extends StatefulWidget {
  const UploadScreen({super.key, required this.onStartScan});

  final VoidCallback onStartScan;

  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen> {
  ParsedTable? _table;
  String? _fileName;
  String? _primaryKey;
  String? _secondaryKey;
  int _spasi = 0;
  bool _busy = false;

  Future<void> _pickFile() async {
    setState(() => _busy = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls', 'csv'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      final name = file.name;
      final ext = name.split('.').last.toLowerCase();

      if (ext == 'xls') {
        if (!mounted) return;
        showSnack(
          context,
          'File .xls (Excel lama 97-2003) tidak didukung. Simpan ulang sebagai .xlsx atau .csv, lalu upload lagi.',
          error: true,
        );
        return;
      }
      final bytes = file.bytes;
      if (bytes == null) {
        if (!mounted) return;
        showSnack(context, 'Tidak bisa membaca file ini.', error: true);
        return;
      }
      final ParsedTable table;
      if (ext == 'csv') {
        table = parseCsv(String.fromCharCodes(bytes));
      } else {
        table = parseXlsx(Uint8List.fromList(bytes));
      }
      setState(() {
        _table = table;
        _fileName = name;
        _primaryKey = table.columns.first;
        _secondaryKey = null;
        _spasi = 0;
      });
    } on FormatException catch (e) {
      if (!mounted) return;
      showSnack(context, e.message, error: true);
    } catch (e) {
      if (!mounted) return;
      showSnack(context, 'Gagal membaca file: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startScan() async {
    final table = _table;
    final primary = _primaryKey;
    if (table == null || primary == null || _fileName == null) return;
    try {
      final session = buildSession(
        fileName: _fileName!,
        table: table,
        primaryKey: primary,
        secondaryKey: _secondaryKey,
        spasiInterval: _spasi,
      );
      final state = context.read<AppState>();
      if (state.session != null) {
        final ok = await confirmDialog(
          context,
          title: 'Upload Ulang?',
          message:
              'Upload baru akan menghapus data & hasil scan sebelumnya. Lanjutkan?',
        );
        if (!ok) return;
      }
      await state.setSession(session);
      if (!mounted) return;
      showSnack(context, 'Siap! ${session.total} data dimuat dari $_fileName.');
      widget.onStartScan();
    } on FormatException catch (e) {
      if (!mounted) return;
      showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final session = state.session;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (session != null) _CurrentDataCard(session: session),
          const SizedBox(height: 12),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Upload Data', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  SizedBox(height: 4),
                  Text('Upload file Excel/CSV untuk mulai mencocokkan data hasil scan.'),
                  SizedBox(height: 4),
                  Text(
                    'Baris pertama harus berisi nama kolom, tanpa baris kosong. '
                    'Pencocokan exact (huruf besar-kecil & spasi ikut dihitung).',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: _busy ? null : _pickFile,
            borderRadius: BorderRadius.circular(14),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                child: Column(
                  children: [
                    Icon(
                      Icons.cloud_upload_outlined,
                      size: 44,
                      color: _busy ? Colors.grey : kNavy,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _busy
                          ? 'Membaca file…'
                          : (_fileName == null ? 'Ketuk untuk pilih file' : _fileName!),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'atau pilih dari penyimpanan HP',
                      style: TextStyle(color: Colors.black54),
                    ),
                    const SizedBox(height: 4),
                    const Text('.xlsx  .csv', style: TextStyle(color: Colors.black45)),
                  ],
                ),
              ),
            ),
          ),
          if (_table != null) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ditemukan ${_table!.rows.length} baris data, ${_table!.columns.length} kolom.',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _primaryKey,
                      decoration: const InputDecoration(
                        labelText: 'Kolom kunci utama',
                        border: OutlineInputBorder(),
                      ),
                      items: _table!.columns
                          .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                          .toList(),
                      onChanged: (v) => setState(() => _primaryKey = v),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      initialValue: _secondaryKey,
                      decoration: const InputDecoration(
                        labelText: 'Kolom kunci kedua (opsional)',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('— Tidak ada —')),
                        ..._table!.columns
                            .where((c) => c != _primaryKey)
                            .map((c) => DropdownMenuItem(value: c, child: Text(c))),
                      ],
                      onChanged: (v) => setState(() => _secondaryKey = v),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      initialValue: _spasi,
                      decoration: const InputDecoration(
                        labelText: 'Spasi (baris kosong antar data valid)',
                        border: OutlineInputBorder(),
                      ),
                      items: List.generate(41, (i) => i)
                          .map(
                            (i) => DropdownMenuItem(
                              value: i,
                              child: Text(i == 0 ? 'Mati' : 'Spasi ($i)'),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setState(() => _spasi = v ?? 0),
                    ),
                    const SizedBox(height: 12),
                    const Text('Pratinjau (5 baris pertama):',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        columns: _table!.columns
                            .map((c) => DataColumn(label: Text(c, style: const TextStyle(fontWeight: FontWeight.bold))))
                            .toList(),
                        rows: _table!.rows
                            .take(5)
                            .map(
                              (r) => DataRow(
                                cells: _table!.columns
                                    .map((c) => DataCell(Text(r[c] ?? '')))
                                    .toList(),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _startScan,
                        icon: const Icon(Icons.qr_code_scanner),
                        label: const Text('Mulai Scan Data'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          const Text(
            'Contoh: kunci utama "TO NUMBER" (cth. TO202609277485A), kunci kedua "LT Number" '
            '(resi, cth. KOM.240718.0961). File contoh tersedia di repo (assets/contoh-data.xlsx).',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ],
      ),
    );
  }
}

class _CurrentDataCard extends StatelessWidget {
  const _CurrentDataCard({required this.session});

  final ScanSessionData session;

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    return Card(
      color: const Color(0xFFE8F5E9),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.check_circle, color: kGreen),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Data aktif: ${session.fileName}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${session.total} data • Kunci: ${session.primaryKey}'
              '${session.secondaryKey != null ? ' + ${session.secondaryKey}' : ''} • '
              'Sudah scan: ${session.scannedCount} • Kode sesi: ${session.sessionCode}',
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await confirmDialog(
                      context,
                      title: 'Hapus Data?',
                      message: 'Data & hasil scan akan dihapus dari perangkat.',
                    );
                    if (ok) {
                      await state.clearSession();
                    }
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Hapus Data'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
