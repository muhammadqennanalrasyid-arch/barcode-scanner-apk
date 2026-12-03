import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../excel_io.dart';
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
  /// (perintah 4: data diexport sesuai filter).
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
      final date = todayIso();
      final name = 'reject-$date.$ext';
      final bytes = ext == 'xlsx'
          ? exportRejectXlsx(rows)
          : utf8Bytes(exportRejectCsv(rows));
      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Simpan export reject',
        fileName: name,
        bytes: bytes,
      );
      if (!context.mounted) return;
      if (path != null) {
        showSnack(context, 'Export reject tersimpan: $path');
      }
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
                    child: const Text('Batal'),                  ),

                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(onPressed: _save, child: const Text('Simpan')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(TextEditingController c, String label, {String? hint, TextInputType? keyboard}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        keyboardType: keyboard,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder()),
      ),
    );
  }
}

/// Detail satu slot ANTERAJA: statistik + hierarki Trip → SMU → TO → Resi.
class SlotDetailScreen extends StatefulWidget {
  const SlotDetailScreen({super.key, required this.slot});

  final int slot;

  @override
  State<SlotDetailScreen> createState() => _SlotDetailScreenState();
}

class _SlotDetailScreenState extends State<SlotDetailScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final r = state.reject;
    final trips = r.trips
        .where((t) => t.courierType == 'anteraja' && t.slot == widget.slot)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    final tripIds = trips.map((t) => t.id).toSet();
    final smus = r.smus.where((s) => tripIds.contains(s.tripId)).toList();
    final smuIds = smus.map((s) => s.id).toSet();
    final tos = r.tos.where((t) => smuIds.contains(t.smuId)).toList();
    final pkgs = r.packages.where((p) => tripIds.contains(p.tripId)).toList();
    final pcs = pkgs.fold<int>(0, (a, p) => a + p.pcs);

    final q = _query.trim().toLowerCase();
    final shownTrips = q.isEmpty
        ? trips
        : trips.where((t) {
            final inTrip = t.title.toLowerCase().contains(q);
            final tripSmus = smus.where((s) => s.tripId == t.id);
            final inSmu = tripSmus.any((s) => s.smuNumber.toLowerCase().contains(q));
            final tripTos = tos.where((to) => tripSmus.any((s) => s.id == to.smuId));
            final inTo = tripTos.any((to) => to.toNumber.toLowerCase().contains(q));
            final inPkg = pkgs
                .where((p) => p.tripId == t.id)
                .any((p) => p.resiNumber.toLowerCase().contains(q));
            return inTrip || inSmu || inTo || inPkg;
          }).toList();

    return Scaffold(
      appBar: AppBar(title: Text('ANTERAJA — SLOT ${widget.slot}')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: StatCard(label: 'Total SMU', value: '${smus.length}')),
                Expanded(child: StatCard(label: 'Total TO', value: '${tos.length}')),
                Expanded(child: StatCard(label: 'Total Resi', value: '${pkgs.length}')),
                Expanded(child: StatCard(label: 'Total PCS', value: '$pcs')),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              decoration: const InputDecoration(
                hintText: 'Cari SMU / TO / Resi…',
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
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AddRejectAnterajaScreen(slot: widget.slot),
                    ),
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah Reject'),
                  style: ElevatedButton.styleFrom(backgroundColor: kOrange, foregroundColor: Colors.white),
                ),
                ElevatedButton.icon(
                  onPressed: () => _shareWhatsApp(context, widget.slot),
                  icon: const Icon(Icons.share),
                  label: const Text('WhatsApp'),
                  style: ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: Colors.white),
                ),
                OutlinedButton.icon(
                  onPressed: () => _copyReport(context, widget.slot),
                  icon: const Icon(Icons.copy),
                  label: const Text('Copy'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _quickScan(context, widget.slot),
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Scan Cepat'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (shownTrips.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('Belum ada reject di slot ini.', textAlign: TextAlign.center),
                ),
              )
            else
              ...shownTrips.map((trip) => _TripCard(trip: trip, slot: widget.slot)),
          ],
        ),
      ),
    );
  }

  String _buildReport(int slot) {
    final r = context.read<AppState>().reject;
    final trips = r.trips.where((t) => t.courierType == 'anteraja' && t.slot == slot).toList();
    final buf = StringBuffer('LAPORAN REJECT ANTERAJA — SLOT $slot\n');
    buf.writeln('Tanggal: ${todayIso()}');
    buf.writeln('================================');
    for (final trip in trips) {
      buf.writeln('\n${trip.title} (${trip.date})');
      final smus = r.smus.where((s) => s.tripId == trip.id);
      for (final smu in smus) {
        buf.writeln('SMU: ${smu.smuNumber} — Tujuan: ${smu.destination}');
        final tos = r.tos.where((t) => t.smuId == smu.id);
        for (final to in tos) {
          buf.writeln('  TO: ${to.toNumber}');
          final pkgs = r.packages.where((p) => p.toId == to.id);
          for (final p in pkgs) {
            buf.writeln('    Resi: ${p.resiNumber} — ${p.pcs} PCS — ${p.status} — ${p.reasonOrDescription}');
          }
        }
      }
      final direct = r.packages.where((p) => p.tripId == trip.id && p.toId == null);
      for (final p in direct) {
        buf.writeln('Resi: ${p.resiNumber} — ${p.pcs} PCS — ${p.status} — ${p.reasonOrDescription}');
      }
    }
    return buf.toString();
  }

  Future<void> _shareWhatsApp(BuildContext context, int slot) async {
    final text = _buildReport(slot);
    final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}');
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        showSnack(context, 'Tidak bisa membuka WhatsApp.', error: true);
      }
    } catch (e) {
      if (context.mounted) showSnack(context, 'Tidak bisa membuka WhatsApp: $e', error: true);
    }
  }

  Future<void> _copyReport(BuildContext context, int slot) async {
    await Clipboard.setData(ClipboardData(text: _buildReport(slot)));
    if (context.mounted) showSnack(context, 'Laporan reject SLOT $slot disalin.');
  }

  Future<void> _quickScan(BuildContext context, int slot) async {
    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _QuickScanDialog(),
    );
    if (code == null || code.isEmpty || !context.mounted) return;
    final state = context.read<AppState>();
    final trips = state.reject.trips
        .where((t) => t.courierType == 'anteraja' && t.slot == slot)
        .toList();
    if (trips.isEmpty) {
      showSnack(context, 'Buat reject dulu di slot ini sebelum Scan Cepat.', error: true);
      return;
    }
    final trip = trips.first;
    // Duplikat di trip yang sama ditolak (perintah 4).
    if (rejectResiExists(state.reject, tripId: trip.id, resi: code)) {
      showSnack(
        context,
        'Resi $code sudah ada di SLOT $slot — tidak disimpan dua kali.',
        error: true,
      );
      return;
    }
    state.reject.packages.add(
      RejectPackage(
        id: newId(),
        tripId: trip.id,
        destination: '',
        resiNumber: code,
        pcs: 1,
        description: '',
        createdDate: todayIso(),
      ),
    );
    await state.saveReject();
    if (context.mounted) showSnack(context, 'Resi $code ditambahkan ke SLOT $slot.');
  }
}

class _TripCard extends StatelessWidget {
  const _TripCard({required this.trip, required this.slot});

  final RejectTrip trip;
  final int slot;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final r = state.reject;
    final smus = r.smus.where((s) => s.tripId == trip.id).toList();
    final pkgs = r.packages.where((p) => p.tripId == trip.id).toList();
    return Card(
      child: ExpansionTile(
        title: Text(trip.title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('${trip.date} • ${smus.length} SMU • ${pkgs.length} Resi'),
        children: [
          ...smus.map((smu) => _SmuTile(smu: smu)),
          ...pkgs.where((p) => p.toId == null).map((p) => _PackageTile(pkg: p)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(
              children: [
                TextButton.icon(
                  onPressed: () => _addSmu(context, trip),
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah SMU'),
                ),
                TextButton.icon(
                  onPressed: () => _addResi(context, trip),
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah Resi'),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.edit, size: 20),
                  tooltip: 'Edit judul',
                  onPressed: () => _editText(
                    context,
                    title: 'Edit Judul Reject',
                    initial: trip.title,
                    onSave: (v) async {
                      final idx = r.trips.indexWhere((t) => t.id == trip.id);
                      if (idx >= 0) {
                        r.trips[idx] = RejectTrip(
                          id: trip.id,
                          courierType: trip.courierType,
                          date: trip.date,
                          slot: trip.slot,
                          title: v,
                        );
                        await state.saveReject();
                      }
                    },
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete, size: 20, color: kRed),
                  tooltip: 'Hapus trip',
                  onPressed: () async {
                    final ok = await confirmDialog(
                      context,
                      title: 'Hapus Reject?',
                      message: 'Trip "${trip.title}" beserta SMU, TO, dan resinya akan dihapus.',
                    );
                    if (ok) {
                      state.deleteTripCascade(trip.id);
                      await state.saveReject();
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _addSmu(BuildContext context, RejectTrip trip) async {
    final smuC = TextEditingController();
    final tujuanC = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah SMU'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: smuC, decoration: const InputDecoration(labelText: 'Nomor SMU', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: tujuanC, decoration: const InputDecoration(labelText: 'Tujuan', border: OutlineInputBorder())),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (saved == true && smuC.text.trim().isNotEmpty && context.mounted) {
      final state = context.read<AppState>();
      state.reject.smus.add(
        RejectSmu(id: newId(), tripId: trip.id, destination: tujuanC.text.trim(), smuNumber: smuC.text.trim()),
      );
      await state.saveReject();
    }
  }

  Future<void> _addResi(BuildContext context, RejectTrip trip) async {
    final resiC = TextEditingController();
    final pcsC = TextEditingController(text: '1');
    final ketC = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Resi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: resiC, decoration: const InputDecoration(labelText: 'Nomor Resi', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: pcsC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Jumlah PCS', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: ketC, decoration: const InputDecoration(labelText: 'Keterangan', border: OutlineInputBorder())),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (saved == true && resiC.text.trim().isNotEmpty && context.mounted) {
      final state = context.read<AppState>();
      // Duplikat di trip yang sama ditolak (perintah 4).
      if (rejectResiExists(state.reject, tripId: trip.id, resi: resiC.text.trim())) {
        showSnack(context, 'Resi ${resiC.text.trim()} sudah ada di reject ini.', error: true);
        return;
      }
      state.reject.packages.add(
        RejectPackage(
          id: newId(),
          tripId: trip.id,
          destination: '',
          resiNumber: resiC.text.trim(),
          pcs: int.tryParse(pcsC.text.trim()) ?? 1,
          description: ketC.text.trim(),
          reason: ketC.text.trim(),
          createdDate: todayIso(),
        ),
      );
      await state.saveReject();
    }
  }
}

class _SmuTile extends StatelessWidget {
  const _SmuTile({required this.smu});

  final RejectSmu smu;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final r = state.reject;
    final tos = r.tos.where((t) => t.smuId == smu.id).toList();
    return ExpansionTile(
      leading: const Icon(Icons.local_shipping, color: kNavy),
      title: Text('SMU: ${smu.smuNumber}', style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(smu.destination.isEmpty ? '${tos.length} TO' : '${smu.destination} • ${tos.length} TO'),
      children: [
        ...tos.map((to) => _ToTile(to: to)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              TextButton.icon(
                onPressed: () async {
                  final toC = TextEditingController();
                  final saved = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Tambah TO'),
                      content: TextField(controller: toC, decoration: const InputDecoration(labelText: 'Nomor TO', border: OutlineInputBorder())),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
                        ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
                      ],
                    ),
                  );
                  if (saved == true && toC.text.trim().isNotEmpty && context.mounted) {
                    state.reject.tos.add(RejectTo(id: newId(), smuId: smu.id, toNumber: toC.text.trim()));
                    await state.saveReject();
                  }
                },
                icon: const Icon(Icons.add),
                label: const Text('Tambah TO'),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.delete, size: 20, color: kRed),
                onPressed: () async {
                  final ok = await confirmDialog(context, title: 'Hapus SMU?', message: 'SMU ${smu.smuNumber} beserta TO & resinya akan dihapus.');
                  if (ok) {
                    final toIds = r.tos.where((t) => t.smuId == smu.id).map((t) => t.id).toSet();
                    r.packages.removeWhere((p) => toIds.contains(p.toId));
                    r.tos.removeWhere((t) => t.smuId == smu.id);
                    r.smus.removeWhere((s) => s.id == smu.id);
                    await state.saveReject();
                  }
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ToTile extends StatelessWidget {
  const _ToTile({required this.to});

  final RejectTo to;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final r = state.reject;
    final pkgs = r.packages.where((p) => p.toId == to.id).toList();
    return ExpansionTile(
      leading: const Icon(Icons.description, color: kOrange),
      title: Text('TO: ${to.toNumber}', style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text('${pkgs.length} Resi'),
      children: [
        ...pkgs.map((p) => _PackageTile(pkg: p)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              TextButton.icon(
                onPressed: () => _scanTo(context, to),
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Scan'),
              ),
              TextButton.icon(
                onPressed: () async {
                  final resiC = TextEditingController();
                  final saved = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Tambah Resi'),
                      content: TextField(controller: resiC, decoration: const InputDecoration(labelText: 'Nomor Resi', border: OutlineInputBorder())),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
                        ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
                      ],
                    ),
                  );
                  if (saved == true && resiC.text.trim().isNotEmpty && context.mounted) {
                    // Duplikat di TO yang sama ditolak (perintah 4).
                    if (rejectResiExists(state.reject, toId: to.id, resi: resiC.text.trim())) {
                      showSnack(context, 'Resi ${resiC.text.trim()} sudah ada di TO ini.', error: true);
                      return;
                    }
                    final pkg = RejectPackage(
                      id: newId(),
                      toId: to.id,
                      tripId: r.smus.firstWhere((s) => s.id == to.smuId).tripId,
                      destination: '',
                      resiNumber: resiC.text.trim(),
                      pcs: 1,
                      description: '',
                      createdDate: todayIso(),
                    );
                    state.reject.packages.add(pkg);
                    await state.saveReject();
                  }
                },
                icon: const Icon(Icons.add),
                label: const Text('Tambah Resi'),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.delete, size: 20, color: kRed),
                onPressed: () async {
                  final ok = await confirmDialog(context, title: 'Hapus TO?', message: 'TO ${to.toNumber} beserta resinya akan dihapus.');
                  if (ok) {
                    r.packages.removeWhere((p) => p.toId == to.id);
                    r.tos.removeWhere((t) => t.id == to.id);
                    await state.saveReject();
                  }
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Scan kamera untuk menambah resi otomatis ke TO yang sedang dibuka
  /// (perintah 4). Duplikat ditolak dengan pesan.
  Future<void> _scanTo(BuildContext context, RejectTo to) async {
    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _QuickScanDialog(),
    );
    if (code == null || code.isEmpty || !context.mounted) return;
    final state = context.read<AppState>();
    if (rejectResiExists(state.reject, toId: to.id, resi: code)) {
      showSnack(
        context,
        'Resi $code sudah ada di TO ini — tidak disimpan dua kali.',
        error: true,
      );
      return;
    }
    final smu = state.reject.smus.firstWhere(
      (s) => s.id == to.smuId,
      orElse: () => RejectSmu(id: '', tripId: '', destination: '', smuNumber: ''),
    );
    state.reject.packages.add(
      RejectPackage(
        id: newId(),
        toId: to.id,
        tripId: smu.tripId,
        destination: '',
        resiNumber: code,
        pcs: 1,
        description: '',
        createdDate: todayIso(),
      ),
    );
    await state.saveReject();
    if (context.mounted) {
      showSnack(context, 'Resi $code ditambahkan ke TO ${to.toNumber}.');
    }
  }
}

class _PackageTile extends StatelessWidget {
  const _PackageTile({required this.pkg});

  final RejectPackage pkg;

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    return ListTile(
      leading: const Icon(Icons.inventory_2, color: kTeal),
      title: Text(pkg.resiNumber, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(
        [
          '${pkg.pcs} PCS',
          pkg.status,
          if (pkg.destination.isNotEmpty) pkg.destination,
          if (pkg.reasonOrDescription.isNotEmpty) pkg.reasonOrDescription,
          if (pkg.officer.isNotEmpty) 'Petugas: ${pkg.officer}',
          if (pkg.note.isNotEmpty) 'Catatan: ${pkg.note}',
        ].join(' • '),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.edit, size: 20),
            tooltip: 'Edit resi',
            onPressed: () => showDialog(
              context: context,
              builder: (_) => _EditPackageDialog(pkg: pkg),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete, size: 20, color: kRed),
            tooltip: 'Hapus resi',
            onPressed: () async {
              final ok = await confirmDialog(context, title: 'Hapus Resi?', message: 'Resi ${pkg.resiNumber} akan dihapus.');
              if (ok) {
                state.reject.packages.removeWhere((p) => p.id == pkg.id);
                await state.saveReject();
              }
            },
          ),
        ],
      ),
    );
  }
}

/// Dialog edit satu resi reject: nomor resi, PCS, tujuan, alasan, status,
/// petugas, catatan (perintah 4: data reject dapat diedit).
class _EditPackageDialog extends StatefulWidget {
  const _EditPackageDialog({required this.pkg});

  final RejectPackage pkg;

  @override
  State<_EditPackageDialog> createState() => _EditPackageDialogState();
}

class _EditPackageDialogState extends State<_EditPackageDialog> {
  late final TextEditingController _resi;
  late final TextEditingController _pcs;
  late final TextEditingController _tujuan;
  late final TextEditingController _alasan;
  late final TextEditingController _petugas;
  late final TextEditingController _catatan;
  late String _status;

  @override
  void initState() {
    super.initState();
    final p = widget.pkg;
    _resi = TextEditingController(text: p.resiNumber);
    _pcs = TextEditingController(text: '${p.pcs}');
    _tujuan = TextEditingController(text: p.destination);
    _alasan = TextEditingController(text: p.reasonOrDescription);
    _petugas = TextEditingController(text: p.officer);
    _catatan = TextEditingController(text: p.note);
    _status = rejectStatuses.contains(p.status) ? p.status : 'sedang diproses';
  }

  @override
  void dispose() {
    _resi.dispose();
    _pcs.dispose();
    _tujuan.dispose();
    _alasan.dispose();
    _petugas.dispose();
    _catatan.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Resi Reject'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _resi,
              decoration: const InputDecoration(labelText: 'Nomor Resi', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _pcs,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Jumlah PCS', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _tujuan,
              decoration: const InputDecoration(labelText: 'Tujuan', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _alasan,
              decoration: const InputDecoration(labelText: 'Alasan Reject', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Status', border: OutlineInputBorder()),
              items: rejectStatuses                  .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                  .toList(),
              onChanged: (v) => setState(() => _status = v ?? 'sedang diproses'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _petugas,
              decoration: const InputDecoration(labelText: 'Petugas', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _catatan,
              decoration: const InputDecoration(labelText: 'Catatan', border: OutlineInputBorder()),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        ElevatedButton(
          onPressed: () async {
            if (_resi.text.trim().isEmpty) {
              showSnack(context, 'Nomor Resi wajib diisi.', error: true);
              return;
            }
            final state = context.read<AppState>();
            final old = widget.pkg;
            final idx = state.reject.packages.indexWhere((p) => p.id == old.id);
            if (idx >= 0) {
              final reason = _alasan.text.trim();
              state.reject.packages[idx] = RejectPackage(
                id: old.id,
                toId: old.toId,
                tripId: old.tripId,
                destination: _tujuan.text.trim(),
                resiNumber: _resi.text.trim(),
                pcs: int.tryParse(_pcs.text.trim()) ?? old.pcs,
                description: reason,
                reason: reason,
                status: _status,
                officer: _petugas.text.trim(),
                note: _catatan.text.trim(),
                createdDate: old.createdDate,
              );
              await state.saveReject();
            }
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

Future<void> _editText(
  BuildContext context, {
  required String title,
  required String initial,
  required Future<void> Function(String value) onSave,
}) async {
  final c = TextEditingController(text: initial);
  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(controller: c, decoration: const InputDecoration(border: OutlineInputBorder())),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
      ],
    ),
  );
  if (saved == true && c.text.trim().isNotEmpty) {
    await onSave(c.text.trim());
  }
}

/// Dialog Scan Cepat: kamera penuh, hasil scan dikembalikan sebagai kode.
///
/// Pola kamera sama seperti tab Scan v1.0.3 (perintah 17/18 — layar putih
/// setelah scan): controller dibuat sekali dengan autoStart: false dan
/// start() hanya dipanggil SATU kali dengan guard; jangan pernah membuat
/// controller baru / memanggil start() dua kali selagi initializing.
/// Saat dialog ditutup (hasil scan / Batal), kamera dihentikan dan
/// controller di-dispose dengan benar supaya halaman Reject kembali
/// tampil normal, bukan layar putih.
class _QuickScanDialog extends StatefulWidget {
  const _QuickScanDialog();

  @override
  State<_QuickScanDialog> createState() => _QuickScanDialogState();
}

class _QuickScanDialogState extends State<_QuickScanDialog> {
  late final MobileScannerController _controller;
  bool _done = false;
  bool _starting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      autoStart: false,
      detectionSpeed: DetectionSpeed.noDuplicates,
    );
    _startCamera();
  }

  Future<void> _startCamera() async {
    if (_starting) return;
    if (_controller.value.isRunning || _controller.value.isStarting) return;
    _starting = true;
    try {
      await _controller.start();
    } on MobileScannerException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.errorCode == MobileScannerErrorCode.permissionDenied
            ? 'Izin kamera ditolak. Aktifkan izin Kamera untuk aplikasi ini di Pengaturan HP.'
            : 'Kamera tidak bisa dibuka: ${e.errorDetails?.message ?? e}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Kamera tidak bisa dibuka: $e');
    } finally {
      _starting = false;
    }
  }

  @override
  void dispose() {
    // Hentikan dulu bila sedang berjalan, lalu dispose. Jangan panggil
    // start/stop lagi setelah ini.
    _controller.stop().catchError((_) {}).whenComplete(() => _controller.dispose());
    super.dispose();
  }

  void _onCode(String value) {
    if (_done || value.isEmpty || !mounted) return;
    _done = true;
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: SizedBox(
        height: 420,
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Scan Cepat — arahkan kamera ke barcode',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            Expanded(
              child: _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(_error!, textAlign: TextAlign.center),
                      ),
                    )
                  : MobileScanner(
                      controller: _controller,
                      onDetect: (capture) {
                        if (_done) return;
                        if (capture.barcodes.isEmpty) return;
                        final value = capture.barcodes.first.rawValue;
                        if (value != null && value.isNotEmpty) _onCode(value);
                      },
                    ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
          ],
        ),
      ),
    );
  }
}

/// SiCepat: statistik + daftar reject + form sederhana.
class SicepatScreen extends StatelessWidget {
  const SicepatScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final r = state.reject;
    final trips = r.trips.where((t) => t.courierType == 'sicepat').toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final tripIds = trips.map((t) => t.id).toSet();
    final pkgs = r.packages.where((p) => tripIds.contains(p.tripId)).toList();
    final pcs = pkgs.fold<int>(0, (a, p) => a + p.pcs);

    return Scaffold(
      appBar: AppBar(title: const Text('SiCepat — Reject'), backgroundColor: const Color(0xFFD92D20)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: StatCard(label: 'Total Resi', value: '${pkgs.length}')),
                Expanded(child: StatCard(label: 'Total PCS', value: '$pcs')),
                Expanded(child: StatCard(label: 'Total Trip', value: '${trips.length}')),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _exportSicepat(context, 'xlsx'),
                    icon: const Icon(Icons.file_download),
                    label: const Text('Export Excel'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _exportSicepat(context, 'csv'),
                    icon: const Icon(Icons.table_chart),
                    label: const Text('Export CSV'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const SicepatHistoryScreen(),
                      ),
                    ),
                    icon: const Icon(Icons.history),
                    label: const Text('Riwayat'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (trips.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('Belum ada reject SiCepat.', textAlign: TextAlign.center),
                ),
              )
            else
              ...trips.map((trip) {
                final tripPkgs = pkgs.where((p) => p.tripId == trip.id).toList();
                return Card(
                  child: ExpansionTile(
                    title: Text(trip.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('${trip.date} • ${tripPkgs.length} Resi'),
                    children: [
                      ...tripPkgs.map((p) => _PackageTile(pkg: p)),
                      Padding(
                        padding: const EdgeInsets.only(right: 8, bottom: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.delete, color: kRed),
                              onPressed: () async {
                                final ok = await confirmDialog(context, title: 'Hapus Reject?', message: 'Reject "${trip.title}" beserta resinya akan dihapus.');
                                if (ok) {
                                  state.deleteTripCascade(trip.id);
                                  await state.saveReject();
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFFD92D20),
        foregroundColor: Colors.white,
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AddRejectSicepatScreen()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Reject'),
      ),
    );
  }

  /// Export reject SiCepat (perintah 5): kolom paling kiri adalah
  /// "Tanggal Export" (tanggal hari export). Setiap export dicatat ke
  /// riwayat supaya bisa dibuka kembali (perintah 5/6).
  Future<void> _exportSicepat(BuildContext context, String ext) async {
    final state = context.read<AppState>();
    final rows = rejectExportRows(state.reject, courier: 'sicepat');
    if (rows.isEmpty) {
      showSnack(context, 'Tidak ada data reject SiCepat untuk diexport.',
          error: true);
      return;
    }
    try {
      final date = todayIso();
      final name = 'reject-sicepat-$date.$ext';
      final bytes = ext == 'xlsx'
          ? exportRejectXlsx(rows, exportDate: date)
          : utf8Bytes(exportRejectCsv(rows, exportDate: date));
      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Simpan export reject SiCepat',
        fileName: name,
        bytes: bytes,
      );
      if (path == null) return;
      await state.addSicepatExport(
        SicepatExportRecord(
          id: newId(),
          exportDate: DateTime.now().toIso8601String(),
          fileName: name,
          rows: rows,
        ),
      );
      if (context.mounted) {
        showSnack(context, 'Export SiCepat tersimpan: $path');
      }
    } catch (e) {
      if (context.mounted) showSnack(context, 'Gagal mengekspor: $e', error: true);
    }
  }
}

/// Riwayat export reject SiCepat (perintah 5/6): daftar export yang sudah
/// dilakukan (tanggal export + jumlah baris + nama file). Ketuk satu
/// riwayat untuk membuka kembali isinya persis seperti saat diexport.
class SicepatHistoryScreen extends StatelessWidget {
  const SicepatHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final history = context.watch<AppState>().sicepatHistory;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Export SiCepat'),
        backgroundColor: const Color(0xFFD92D20),
      ),
      body: history.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Belum ada riwayat export SiCepat.\n\nExport dulu dari menu SiCepat, '
                  'riwayatnya akan muncul di sini.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: history.length,
              itemBuilder: (ctx, i) {
                final rec = history[i];
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.history, color: kNavy),
                    title: Text(
                      formatDateTime(rec.exportDate),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${rec.rowCount} baris • ${rec.fileName}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            SicepatHistoryDetailScreen(record: rec),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

/// Isi satu riwayat export SiCepat: daftar baris seperti saat diexport,
/// plus tombol simpan ulang ke .xlsx / .csv.
class SicepatHistoryDetailScreen extends StatelessWidget {
  const SicepatHistoryDetailScreen({super.key, required this.record});

  final SicepatExportRecord record;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Riwayat Export'),
        backgroundColor: const Color(0xFFD92D20),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Export: ${formatDateTime(record.exportDate)}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            Text('${record.rowCount} baris • ${record.fileName}'),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _saveAgain(context, 'xlsx'),
                    icon: const Icon(Icons.file_download),
                    label: const Text('Simpan Ulang (.xlsx)'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _saveAgain(context, 'csv'),
                    icon: const Icon(Icons.table_chart),
                    label: const Text('Simpan Ulang (.csv)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...record.rows.map(
              (row) => Card(
                child: ListTile(
                  leading: const Icon(Icons.inventory_2, color: kTeal),
                  title: Text(row.resi,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                    [
                      row.date,
                      if (row.smu.isNotEmpty) 'SMU ${row.smu}',
                      if (row.to.isNotEmpty) 'TO ${row.to}',
                      row.status,
                      if (row.officer.isNotEmpty) row.officer,
                    ].join(' • '),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveAgain(BuildContext context, String ext) async {
    try {
      final exportDate = record.exportDate.length >= 10
          ? record.exportDate.substring(0, 10)
          : todayIso();
      final bytes = ext == 'xlsx'
          ? exportRejectXlsx(record.rows, exportDate: exportDate)
          : utf8Bytes(exportRejectCsv(record.rows, exportDate: exportDate));
      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Simpan ulang export SiCepat',
        fileName: record.fileName.endsWith('.$ext')
            ? record.fileName
            : 'reject-sicepat-$exportDate.$ext',
        bytes: bytes,
      );
      if (path != null && context.mounted) {
        showSnack(context, 'Tersimpan: $path');
      }
    } catch (e) {
      if (context.mounted) showSnack(context, 'Gagal menyimpan: $e', error: true);
    }
  }
}

/// Form Tambah Reject SiCepat (lebih sederhana dari ANTERAJA).
class AddRejectSicepatScreen extends StatefulWidget {
  const AddRejectSicepatScreen({super.key});

  @override
  State<AddRejectSicepatScreen> createState() => _AddRejectSicepatScreenState();
}

class _AddRejectSicepatScreenState extends State<AddRejectSicepatScreen> {
  String _date = todayIso();
  final _tujuan = TextEditingController();
  final _smu = TextEditingController();
  final _to = TextEditingController();
  final _resi = TextEditingController();
  final _pcs = TextEditingController(text: '1');
  final _alasan = TextEditingController();
  final _petugas = TextEditingController();
  final _catatan = TextEditingController();
  String _status = 'sedang diproses';

  @override
  void dispose() {
    _tujuan.dispose();
    _smu.dispose();
    _to.dispose();
    _resi.dispose();
    _pcs.dispose();
    _alasan.dispose();
    _petugas.dispose();
    _catatan.dispose();
    super.dispose();
  }

  Future<void> _scanResi() async {
    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _QuickScanDialog(),
    );
    if (code != null && code.isNotEmpty) {
      setState(() => _resi.text = code);
    }
  }

  Future<void> _save() async {
    if (_resi.text.trim().isEmpty) {
      showSnack(context, 'Nomor Resi wajib diisi.', error: true);
      return;
    }
    final state = context.read<AppState>();
    final trip = RejectTrip(
      id: newId(),
      courierType: 'sicepat',
      date: _date,
      title: 'REJECT ${_tujuan.text.trim().isEmpty ? '' : _tujuan.text.trim()}'.trim(),
    );
    state.reject.trips.add(trip);
    String? toId;
    if (_smu.text.trim().isNotEmpty) {
      final smu = RejectSmu(
        id: newId(),
        tripId: trip.id,
        destination: _tujuan.text.trim(),
        smuNumber: _smu.text.trim(),
      );
      state.reject.smus.add(smu);
      if (_to.text.trim().isNotEmpty) {
        final to = RejectTo(id: newId(), smuId: smu.id, toNumber: _to.text.trim());
        state.reject.tos.add(to);
        toId = to.id;
      }
    }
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
    await state.saveReject();
    if (!mounted) return;
    showSnack(context, 'Reject SiCepat tersimpan.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tambah Reject — SiCepat'), backgroundColor: const Color(0xFFD92D20)),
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
            _field(_tujuan, 'Tujuan'),
            _field(_smu, 'Nomor SMU', hint: 'Opsional — isi bila ada'),
            _field(_to, 'Nomor TO', hint: 'Opsional — isi bila ada'),
            Row(
              children: [
                Expanded(child: _field(_resi, 'Nomor Resi')),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: _scanResi,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Scan'),
                ),
              ],
            ),
            _field(_pcs, 'Jumlah PCS', keyboard: TextInputType.number),
            _field(_alasan, 'Alasan Reject'),
            DropdownButtonFormField<String>(
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Status', border: OutlineInputBorder()),
              items: rejectStatuses
                  .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                  .toList(),
              onChanged: (v) => setState(() => _status = v ?? 'sedang diproses'),
            ),
            const SizedBox(height: 12),
            _field(_petugas, 'Petugas'),
            _field(_catatan, 'Catatan'),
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
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(TextEditingController c, String label, {String? hint, TextInputType? keyboard}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        keyboardType: keyboard,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder()),
      ),
    );
  }
}
