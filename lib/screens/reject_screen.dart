import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../excel_io.dart';
import '../export_save.dart';
import '../main.dart';
import '../models.dart';
import '../store.dart';

/// MENU REJECT: kartu ANTERAJA & SiCepat, cari & filter, export, ringkasan,
/// statistik hari ini, statistik per slot.
class RejectMenuScreen extends StatefulWidget {
  const RejectMenuScreen({super.key});

  @override
  State<RejectMenuScreen> createState() => _RejectMenuScreenState();
}

class _RejectMenuScreenState extends State<RejectMenuScreen> {
  String _query = '';
  String? _courierFilter; // null = semua kurir
  String? _statusFilter; // null = semua status

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final r = state.reject;
    final today = todayIso();

    final anterajaTrips = r.trips.where((t) => t.courierType == 'anteraja' && t.date == today).toList();
    final anterajaTripIds = anterajaTrips.map((t) => t.id).toSet();
    final anterajaSmus = r.smus.where((s) => anterajaTripIds.contains(s.tripId)).length;
    final anterajaTos = r.tos
        .where((t) => r.smus.any((s) => s.id == t.smuId && anterajaTripIds.contains(s.tripId)))
        .length;
    final anterajaPkgs = r.packages.where((p) => anterajaTripIds.contains(p.tripId)).toList();
    final anterajaPcs = anterajaPkgs.fold<int>(0, (a, p) => a + p.pcs);

    final scTrips = r.trips.where((t) => t.courierType == 'sicepat' && t.date == today).toList();
    final scTripIds = scTrips.map((t) => t.id).toSet();
    final scPkgs = r.packages.where((p) => scTripIds.contains(p.tripId)).toList();
    final scPcs = scPkgs.fold<int>(0, (a, p) => a + p.pcs);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'MENU REJECT',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: kNavy),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _CourierCard(
                  title: 'ANTERAJA',
                  subtitle: 'Slot 1–8',
                  color: kNavy,
                  icon: Icons.local_shipping,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AnterajaScreen()),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _CourierCard(
                  title: 'SiCepat Express',
                  subtitle: 'SICEPAT',
                  color: const Color(0xFFD92D20),
                  icon: Icons.inventory_2,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SicepatScreen()),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Cari & Filter Reject',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          TextField(
            decoration: const InputDecoration(
              hintText: 'Cari resi / TO / SMU / tanggal / kurir…',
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
            runSpacing: 4,
            children: [
              _filterChip('Semua Kurir', _courierFilter == null,
                  () => setState(() => _courierFilter = null)),
              _filterChip('ANTERAJA', _courierFilter == 'anteraja',
                  () => setState(() => _courierFilter = 'anteraja')),
              _filterChip('SICEPAT', _courierFilter == 'sicepat',
                  () => setState(() => _courierFilter = 'sicepat')),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              _filterChip('Semua Status', _statusFilter == null,
                  () => setState(() => _statusFilter = null)),
              ...rejectStatuses.map(
                (s) => _filterChip(
                  s,
                  _statusFilter == s,
                  () => setState(() => _statusFilter = s),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _RejectSearchResults(
            query: _query,
            courier: _courierFilter,
            status: _statusFilter,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _exportReject(context, 'xlsx'),
                  icon: const Icon(Icons.file_download),
                  label: const Text('Export Excel'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _exportReject(context, 'csv'),
                  icon: const Icon(Icons.table_chart),
                  label: const Text('Export CSV'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _deleteAllReject(context),
            icon: const Icon(Icons.delete_forever, color: kRed),
            label: const Text('Hapus Semua Data Reject',
                style: TextStyle(color: kRed)),
          ),
          const SizedBox(height: 16),
          const Text('Ringkasan Reject',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          _RejectSummaryCards(),
          const SizedBox(height: 16),
          const Text('Statistik Hari Ini — ANTERAJA', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: StatCard(label: 'Reject Hari Ini', value: '${anterajaTrips.length}')),
              Expanded(child: StatCard(label: 'Total PCS', value: '$anterajaPcs')),
              Expanded(child: StatCard(label: 'Total SMU', value: '$anterajaSmus')),
            ],
          ),
          Row(
            children: [
              Expanded(child: StatCard(label: 'Total TO', value: '$anterajaTos')),
              Expanded(child: StatCard(label: 'Total Resi', value: '${anterajaPkgs.length}')),
              const Expanded(child: SizedBox()),
            ],
          ),
          const SizedBox(height: 12),
          const Text('Statistik Hari Ini — SiCepat', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: StatCard(label: 'Reject Hari Ini', value: '${scTrips.length}')),
              Expanded(child: StatCard(label: 'Total PCS', value: '$scPcs')),
              Expanded(child: StatCard(label: 'Total Resi', value: '${scPkgs.length}')),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Statistik per Slot ANTERAJA', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          ...List.generate(8, (i) {
            final slot = i + 1;
            final trips = r.trips.where((t) => t.courierType == 'anteraja' && t.slot == slot).toList();
            final tripIds = trips.map((t) => t.id).toSet();
            final smuCount = r.smus.where((s) => tripIds.contains(s.tripId)).length;
            final smuIds = r.smus.where((s) => tripIds.contains(s.tripId)).map((s) => s.id).toSet();
            final toCount = r.tos.where((t) => smuIds.contains(t.smuId)).length;
            final toIds = r.tos.where((t) => smuIds.contains(t.smuId)).map((t) => t.id).toSet();
            final pkgs = r.packages.where((p) => toIds.contains(p.toId)).toList();
            final pcs = pkgs.fold<int>(0, (a, p) => a + p.pcs);
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: kNavy,
                  foregroundColor: Colors.white,
                  child: Text('$slot', style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
                title: Text('SLOT $slot', style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('$smuCount SMU · $toCount TO · ${pkgs.length} Resi · $pcs PCS'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => SlotDetailScreen(slot: slot)),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _filterChip(String label, bool selected, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: kYellow,
      onSelected: (_) => onTap(),
    );
  }

  /// Export reject ke Excel/CSV mengikuti filter yang sedang aktif
  /// (perintah 4: data diexport sesuai filter). Autosave + pop-up
  /// "Buka Hasil Export" (perintah 4 Des 2026).
  Future<void> _exportReject(BuildContext context, String ext) async {
    final state = context.read<AppState>();
    final rows = rejectExportRows(
      state.reject,
      courier: _courierFilter,
      status: _statusFilter,
      query: _query,
    );
    if (rows.isEmpty) {
      showSnack(context, 'Tidak ada data reject untuk diexport.', error: true);
      return;
    }
    try {
      final name = autosaveExportFileName('reject', ext);
      final bytes = ext == 'xlsx'
          ? exportRejectXlsx(rows)
          : utf8Bytes(exportRejectCsv(rows));
      final file = await saveExportToDocuments(name, bytes);
      if (!context.mounted) return;
      await showExportSavedDialog(context, fileName: name, filePath: file.path);
    } catch (e) {
      if (context.mounted) showSnack(context, 'Gagal mengekspor: $e', error: true);
    }
  }

  /// Hapus SEMUA data reject dengan konfirmasi (perintah 4).
  Future<void> _deleteAllReject(BuildContext context) async {
    final state = context.read<AppState>();
    if (state.reject.packages.isEmpty && state.reject.trips.isEmpty) {
      showSnack(context, 'Tidak ada data reject untuk dihapus.');
      return;
    }
    final ok = await confirmDialog(
      context,
      title: 'Hapus Semua Data Reject?',
      message:
          'Seluruh data reject ANTERAJA & SiCepat (SMU, TO, dan resi) akan '
          'dihapus permanen dari perangkat. Tindakan ini tidak bisa dibatalkan.',
      okLabel: 'Hapus Semua',
    );
    if (!ok) return;
    state.reject.trips.clear();
    state.reject.smus.clear();
    state.reject.tos.clear();
    state.reject.packages.clear();
    await state.saveReject();
    if (context.mounted) showSnack(context, 'Semua data reject sudah dihapus.');
  }
}

/// Ringkasan jumlah reject per kurir dan per status (perintah 4).
class _RejectSummaryCards extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final r = context.watch<AppState>().reject;
    final byCourier = rejectCountByCourier(r);
    final byStatus = rejectCountByStatus(r);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: StatCard(
                label: 'ANTERAJA',
                value: '${byCourier['anteraja'] ?? 0} resi',
              ),
            ),
            Expanded(
              child: StatCard(
                label: 'SICEPAT',
                value: '${byCourier['sicepat'] ?? 0} resi',
              ),
            ),
            Expanded(
              child: StatCard(
                label: 'Total Resi',
                value: '${r.packages.length}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: rejectStatuses.map((s) {
            return Chip(
              label: Text('$s: ${byStatus[s] ?? 0}'),
              backgroundColor: const Color(0xFFFFF3E0),
            );
          }).toList(),
        ),
      ],
    );
  }
}

/// Hasil pencarian & filter reject: daftar resi (datar) dengan edit/hapus.
class _RejectSearchResults extends StatelessWidget {
  const _RejectSearchResults({
    required this.query,
    required this.courier,
    required this.status,
  });

  final String query;
  final String? courier;
  final String? status;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final r = state.reject;
    final rows = rejectExportRows(r, courier: courier, status: status, query: query);
    final hasFilter = query.trim().isNotEmpty || courier != null || status != null;
    if (!hasFilter) {
      return Text(
        '${r.packages.length} resi reject tersimpan.',
        style: const TextStyle(color: Colors.black54),
      );
    }
    if (rows.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('Tidak ada reject yang cocok dengan pencarian/filter.',
              textAlign: TextAlign.center),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${rows.length} resi ditemukan',
            style: const TextStyle(color: Colors.black54)),
        const SizedBox(height: 6),
        ...rows.map((row) {
          final pkg = r.packages.firstWhere(
            (p) => p.id == row.packageId,
            orElse: () => RejectPackage(
              id: '',
              tripId: '',
              destination: '',
              resiNumber: row.resi,
              pcs: 0,
              description: '',
            ),
          );
          return Card(
            child: ListTile(
              leading: const Icon(Icons.inventory_2, color: kTeal),
              title: Text(row.resi,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(
                [
                  row.courier,
                  if (row.smu.isNotEmpty) 'SMU ${row.smu}',
                  if (row.to.isNotEmpty) 'TO ${row.to}',
                  row.status,
                  if (row.officer.isNotEmpty) row.officer,
                ].join(' • '),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (pkg.id.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.edit, size: 20),
                      tooltip: 'Edit resi',
                      onPressed: () => showDialog(
                        context: context,
                        builder: (_) => _EditPackageDialog(pkg: pkg),
                      ),
                    ),
                  if (pkg.id.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.delete, size: 20, color: kRed),
                      tooltip: 'Hapus resi',
                      onPressed: () async {
                        final ok = await confirmDialog(
                          context,
                          title: 'Hapus Resi?',
                          message: 'Resi ${pkg.resiNumber} akan dihapus.',
                        );
                        if (ok) {
                          state.reject.packages
                              .removeWhere((p) => p.id == pkg.id);
                          await state.saveReject();
                        }
                      },
                    ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _CourierCard extends StatelessWidget {
  const _CourierCard({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Card(
        color: color,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 12),
          child: Column(
            children: [
              Icon(icon, color: Colors.white, size: 40),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14),
              ),
              Text(subtitle, style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Daftar 8 slot ANTERAJA.
class AnterajaScreen extends StatelessWidget {
  const AnterajaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ANTERAJA — Pilih Slot')),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: 8,
        itemBuilder: (ctx, i) {
          final slot = i + 1;
          return Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: kNavy,
                foregroundColor: Colors.white,
                child: Text('$slot', style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
              title: Text('SLOT $slot', style: const TextStyle(fontWeight: FontWeight.bold)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => SlotDetailScreen(slot: slot)),
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kOrange,
        foregroundColor: Colors.white,
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AddRejectAnterajaScreen()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Reject'),
      ),
    );
  }
}

/// Form Tambah Reject ANTERAJA.
class AddRejectAnterajaScreen extends StatefulWidget {
  const AddRejectAnterajaScreen({super.key, this.slot});

  final int? slot;

  @override
  State<AddRejectAnterajaScreen> createState() => _AddRejectAnterajaScreenState();
}

class _AddRejectAnterajaScreenState extends State<AddRejectAnterajaScreen> {
  String _date = todayIso();
  int _slot = 1;
  final _title = TextEditingController();
  final _smu = TextEditingController();
  final _to = TextEditingController();
  final _resi = TextEditingController();
  final _tujuan = TextEditingController();
  final _alasan = TextEditingController();
  final _petugas = TextEditingController();
  final _catatan = TextEditingController();
  final _pcs = TextEditingController(text: '1');
  String _status = 'sedang diproses';

  @override
  void initState() {
    super.initState();
    _slot = widget.slot ?? 1;
  }

  @override
  void dispose() {
    _title.dispose();
    _smu.dispose();
    _to.dispose();
    _resi.dispose();
    _tujuan.dispose();
    _alasan.dispose();
    _petugas.dispose();
    _catatan.dispose();
    _pcs.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_smu.text.trim().isEmpty && _to.text.trim().isEmpty && _resi.text.trim().isEmpty) {
      showSnack(context, 'Isi minimal salah satu: Nomor SMU, TO, atau Resi.', error: true);
      return;
    }
    final state = context.read<AppState>();
    final trip = RejectTrip(
      id: newId(),
      courierType: 'anteraja',
      date: _date,
      slot: _slot,
      title: _title.text.trim().isEmpty ? 'REJECT SLOT $_slot' : _title.text.trim(),
    );
    state.reject.trips.add(trip);
    String? smuId;
    String? toId;
    if (_smu.text.trim().isNotEmpty) {
      final smu = RejectSmu(
        id: newId(),
        tripId: trip.id,
        destination: _tujuan.text.trim(),
        smuNumber: _smu.text.trim(),
      );
      state.reject.smus.add(smu);
      smuId = smu.id;
    }
    if (_to.text.trim().isNotEmpty && smuId != null) {
      final to = RejectTo(id: newId(), smuId: smuId, toNumber: _to.text.trim());
      state.reject.tos.add(to);
      toId = to.id;
    }
    if (_resi.text.trim().isNotEmpty) {
      final reason = _alasan.text.trim();
      state.reject.packages.add(
        RejectPackage(
          id: newId(),
          toId: toId,
          tripId: trip.id,
          destination: _tujuan.text.trim(),
          resiNumber: _resi.text.trim(),
          pcs: int.tryParse(_pcs.text.trim()) ?? 1,
          description: reason,
          reason: reason,
          status: _status,
          officer: _petugas.text.trim(),
          note: _catatan.text.trim(),
          createdDate: _date,
        ),
      );
    }
    await state.saveReject();
    if (!mounted) return;
    showSnack(context, 'Reject tersimpan di SLOT $_slot.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tambah Reject — ANTERAJA')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Tanggal'),
              subtitle: Text(_date),
              trailing: IconButton(
                icon: const Icon(Icons.calendar_today),
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: DateTime.tryParse(_date) ?? DateTime.now(),
                    firstDate: DateTime(2024),
                    lastDate: DateTime(2030),
                  );
                  if (picked != null) {
                    setState(() {
                      _date =
                          '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                    });
                  }
                },
              ),
            ),
            DropdownButtonFormField<int>(
              initialValue: _slot,
              decoration: const InputDecoration(labelText: 'Slot', border: OutlineInputBorder()),
              items: List.generate(8, (i) => i + 1)
                  .map((s) => DropdownMenuItem(value: s, child: Text('SLOT $s')))
                  .toList(),
              onChanged: (v) => setState(() => _slot = v ?? 1),
            ),
            const SizedBox(height: 12),
            _field(_title, 'Judul Reject', hint: 'cth. REJECTED RA GATRAN'),
            _field(_smu, 'Nomor SMU', hint: 'cth. 888-78541257'),
            _field(_to, 'Nomor TO', hint: 'cth. TO202609277485A'),
            _field(_resi, 'Nomor Resi', hint: 'cth. nomor resi AnterAja'),
            _field(_tujuan, 'Tujuan', hint: 'cth. CGK, BTH, KNO, BTH, BTH'),
            _field(_alasan, 'Alasan Reject', hint: 'cth. AEROSOL, BATERAI AKI, TUMBUHAN...'),
            DropdownButtonFormField<String>(
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Status', border: OutlineInputBorder()),
              items: rejectStatuses
                  .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                  .toList(),
              onChanged: (v) => setState(() => _status = v ?? 'sedang diproses'),
            ),
            const SizedBox(height: 12),
            _field(_petugas, 'Petugas', hint: 'Nama petugas yang menangani'),
            _field(_catatan, 'Catatan', hint: 'Catatan tambahan (opsional)'),
            _field(_pcs, 'Jumlah PCS', keyboard: TextInputType.number),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(onPressed: _save, child: const Text('Simpan')),
                ),
              ],
