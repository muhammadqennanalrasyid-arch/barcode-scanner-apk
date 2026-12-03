import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../excel_io.dart';
import '../export_save.dart';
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

  /// Filter kelompok dari kartu ringkasan (null = semua kelompok).
  String? _groupFilter;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final session = state.session;
    if (session == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Belum Ada Hasil Scan\\n\\nUpload data dulu di tab Upload, lalu scan di tab Scan.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: Colors.black54),
          ),
        ),
      );
    }

    final latest = session.latestScanned;
    final summaries = groupSummaries(session);
    // Filter kelompok yang dipilih bisa basi bila sesi berganti (upload
    // baru): abaikan bila nama kelompoknya tidak ada di sesi ini.
    final activeGroup = _groupFilter != null &&
            summaries.any((g) => g.group == _groupFilter)
        ? _groupFilter
        : null;
    var items = orderedResultItems(session, targetGroup: activeGroup);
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
          const Text(
            'Ringkasan kelompok',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 6),
          ...summaries.map(
            (g) => _GroupSummaryCard(
              summary: g,
              selected: activeGroup == g.group,
              onTap: () => setState(
                () => _groupFilter = activeGroup == g.group ? null : g.group,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _export(context, session, 'xlsx'),
                  icon: const Icon(Icons.file_download),
                  label: const Text('Ekspor Excel'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _export(context, session, 'csv'),
                  icon: const Icon(Icons.table_chart),
                  label: const Text('Ekspor CSV'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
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
          if (activeGroup != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: InputChip(
                  label: Text('Kelompok: $activeGroup'),
                  deleteIcon: const Icon(Icons.close, size: 18),
                  onDeleted: () => setState(() => _groupFilter = null),
                ),
              ),
            ),
          const SizedBox(height: 8),
          Text('${items.length} baris ditampilkan', style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 6),
          ..._buildItemWidgets(items, summaries),
          const SizedBox(height: 12),
          const Text(
            'Daftar di atas mengikuti urutan yang sama seperti export: '
            'data yang sudah discan di ATAS sesuai urutan scan, '
            'dipisah 1 baris kosong tiap kelompok berisi jumlah KG kelompok; '
            'di bawahnya data yang belum discan + 1 baris kosong berisi '
            'jumlah total KG-nya. File tersimpan otomatis, lalu muncul '
            'pop-up untuk membuka hasil export.',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ],
      ),
    );
  }

  /// Daftar baris hasil dengan urutan yang SAMA seperti export (perintah
  /// 4 Des 2026): data yang sudah discan di ATAS sesuai urutan scan,
  /// data yang belum discan di BAWAH sesuai urutan file. Di akhir
  /// bagian sudah-scan disisipkan 1 baris pemisah per kelompok yang
  /// sudah klop (perintah 3), konsisten dengan export. Baris yang sudah
  /// discan berlatar HIJAU, yang belum berlatar MERAH (perintah 2).
  /// Daftar ini TIDAK menampilkan baris kosong spasi (hanya di export).
  List<Widget> _buildItemWidgets(
    List<ScanItem> items,
    List<GroupSummary> summaries,
  ) {
    final widgets = <Widget>[];
    final scanned = items.where((e) => e.scanned).toList();
    final unscanned = items.where((e) => !e.scanned).toList();
    for (final item in scanned) {
      widgets.add(_itemCard(item));
    }
    // Pemisah klop di akhir bagian sudah-scan: hanya kelompok yang
    // sudah klop DAN punya item yang tampil di daftar ini (jadi tetap
    // benar saat daftar difilter kelompok / pencarian).
    final displayedGroups = scanned.map(targetGroupOf).toSet();
    for (final s in summaries) {
      if (s.isComplete && displayedGroups.contains(s.group)) {
        widgets.add(_GroupSeparator(summary: s));
      }
    }
    for (final item in unscanned) {
      widgets.add(_itemCard(item));
    }
    return widgets;
  }

  Widget _itemCard(ScanItem item) {
    return Card(
      // Perintah 2: sudah discan = hijau, belum = merah.
      color: item.scanned
          ? const Color(0xFFE8F5E9)
          : const Color(0xFFFDECEA),
      child: ListTile(
        leading: Icon(
          item.scanned ? Icons.check_circle : Icons.radio_button_unchecked,
          color: item.scanned ? kGreen : kRed,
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
            color: item.scanned ? kGreen : kRed,
          ),
        ),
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

  /// Export hasil scan (xlsx/csv): autosave ke dokumen aplikasi, lalu
  /// pop-up "Buka Hasil Export" (perintah 4 Des 2026).
  Future<void> _export(BuildContext context, ScanSessionData session, String ext) async {
    try {
      final bytes = ext == 'xlsx'
          ? exportResultsXlsx(session)
          : utf8Bytes(exportResultsCsv(session));
      final name = autosaveExportFileName('hasil-scan', ext);
      final file = await saveExportToDocuments(name, bytes);
      if (!context.mounted) return;
      await showExportSavedDialog(context, fileName: name, filePath: file.path);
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

/// Satu kartu ringkasan kelompok: nama, jumlah data, total KG (2 desimal),
/// jumlah sudah scan, pill status, dan progress bar. Ketuk = filter daftar
/// ke kelompok itu saja (ketuk lagi untuk membersihkan).
class _GroupSummaryCard extends StatelessWidget {
  const _GroupSummaryCard({
    required this.summary,
    required this.selected,
    required this.onTap,
  });

  final GroupSummary summary;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final pillColor =
        s.isComplete ? kGreen : (s.isStarted ? Colors.blue : Colors.grey);
    return Card(
      color: selected ? const Color(0xFFFFF8E1) : Colors.white,
      shape: selected
          ? RoundedRectangleBorder(
              side: const BorderSide(color: kYellow, width: 2),
              borderRadius: BorderRadius.circular(12),
            )
          : null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      s.group.isEmpty ? 'Tanpa Kelompok' : s.group,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: pillColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      s.statusLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${s.total} data • ${s.scanned} sudah scan • '
                '${s.totalWeight.toStringAsFixed(2)} KG',
                style: const TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: s.progress,
                backgroundColor: Colors.grey.shade300,
                color: kGreen,
                minHeight: 6,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pemisah kelompok klop di daftar Hasil (perintah 3): 1 baris pemisah
/// berisi nama kelompok yang sudah klop, jumlah data, dan total KG-nya,
/// diletakkan di akhir bagian sudah-scan (konsisten dengan export).
/// Kelompok yang belum klop tidak mendapat baris pemisah.
class _GroupSeparator extends StatelessWidget {
  const _GroupSeparator({required this.summary});

  final GroupSummary summary;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: s.isComplete ? const Color(0xFFE8F5E9) : const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: s.isComplete ? kGreen : kOrange,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Icon(
            s.isComplete ? Icons.check_circle : Icons.layers,
            color: s.isComplete ? kGreen : kOrange,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Kelompok ${s.group.isEmpty ? 'Tanpa Kelompok' : s.group} '
              '${s.isComplete ? 'selesai' : ''} • ${s.total} data • '
              '${s.totalWeight.toStringAsFixed(2)} KG',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
          if (s.isComplete)
            const Text(
              'Selesai',
              style: TextStyle(
                color: kGreen,
                fontWeight: FontWeight.w900,
                fontSize: 12,
              ),
            ),
        ],
      ),
    );
  }
}
