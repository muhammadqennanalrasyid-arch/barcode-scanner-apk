import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../excel_io.dart';
import '../main.dart';
import '../models.dart';
import '../store.dart';

enum _Filter { semua, sudah, belum }

/// Tab Hasil: ringkasan, filter, pencarian, ekspor Excel, reset.
class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key});

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  _Filter _filter = _Filter.semua;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final session = state.session;
    if (session == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Belum Ada Hasil Scan\n\nUpload data dulu di tab Upload, lalu scan di tab Scan.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: Colors.black54),
          ),
        ),
      );
    }

    final latest = session.latestScanned;
    var items = session.items;
    if (_filter == _Filter.sudah) {
      items = items.where((e) => e.scanned).toList();
    } else if (_filter == _Filter.belum) {
      items = items.where((e) => !e.scanned).toList();
    }
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      items = items
          .where((e) =>
              e.code.toLowerCase().contains(q) ||
              (e.secondaryCode ?? '').toLowerCase().contains(q) ||
              e.row.values.any((v) => v.toLowerCase().contains(q)))
          .toList();
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: StatCard(
                  label: 'Progress Scan',
                  value: '${(session.progress * 100).toStringAsFixed(0)}%',
                  color: kGreen,
                ),
              ),
              Expanded(child: StatCard(label: 'Total Data', value: '${session.total}')),
              Expanded(
                child: StatCard(
                  label: 'Total Berat (KG)',
                  value: _fmtKg(session.totalWeight),
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: StatCard(label: 'Sudah Scan', value: '${session.scannedCount}', color: kGreen),
              ),
              Expanded(
                child: StatCard(label: 'Belum Scan', value: '${session.remaining}', color: kOrange),
              ),
              Expanded(
                child: StatCard(
                  label: 'Scan Terbaru',
                  value: latest == null ? '-' : latest.code,
                ),
              ),
            ],
          ),
          if (latest != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Terakhir: ${latest.code} • ${formatDateTime(latest.scannedAt)}',
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _export(context, session),
                  icon: const Icon(Icons.file_download),
                  label: const Text('Ekspor Excel'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await confirmDialog(
                      context,
                      title: 'Reset Hasil Scan?',
                      message: 'Semua status scan akan dihapus. Data tetap tersimpan.',
                    );
                    if (ok) {
                      await state.resetScanStatus();
                      if (context.mounted) showSnack(context, 'Status scan sudah direset.');
                    }
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reset'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            decoration: const InputDecoration(
              hintText: 'Cari kode / resi / nama…',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
              filled: true,
              fillColor: Colors.white,
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              _chip('Semua', _Filter.semua),
              _chip('Sudah Scan', _Filter.sudah),
              _chip('Belum Scan', _Filter.belum),
            ],
          ),
          const SizedBox(height: 8),
          Text('${items.length} baris ditampilkan', style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 6),
          ...items.map(
            (item) => Card(
              child: ListTile(
                leading: Icon(
                  item.scanned ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: item.scanned ? kGreen : Colors.grey,
                ),
                title: Text(item.code, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(
                  [
                    if (item.group.isNotEmpty) 'Kelompok: ${item.group}',
                    if ((item.row['KG'] ?? '').isNotEmpty) '${item.row['KG']} KG',
                    if (item.scannedAt != null) formatDateTime(item.scannedAt),
                  ].join(' • '),
                ),
                trailing: Text(
                  item.scanned ? 'Sudah Scan' : 'Belum Scan',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: item.scanned ? kGreen : kOrange,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Ekspor menyertakan kolom Status (Sudah Scan / Belum Scan), baris pemisah '
            'antar kelompok berisi total KG kelompok, dan spasi sesuai pengaturan.',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, _Filter value) {
    final selected = _filter == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: kYellow,
      onSelected: (_) => setState(() => _filter = value),
    );
  }

  Future<void> _export(BuildContext context, ScanSessionData session) async {
    try {
      final bytes = exportResultsXlsx(session);
      final name = exportFileName('xlsx');
      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Simpan hasil scan',
        fileName: name,
        bytes: bytes,
      );
      if (!context.mounted) return;
      if (path != null) {
        showSnack(context, 'Hasil scan tersimpan: $path');
      } else {
        showSnack(context, 'Ekspor dibatalkan.');
      }
    } catch (e) {
      if (!context.mounted) return;
      showSnack(context, 'Gagal mengekspor: $e', error: true);
    }
  }

  String _fmtKg(double v) {
    if (v == v.truncateToDouble()) return v.toInt().toString();
    return v.toStringAsFixed(1);
  }
}
