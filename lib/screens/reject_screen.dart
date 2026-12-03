import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../main.dart';
import '../models.dart';
import '../store.dart';

/// MENU REJECT: kartu SPX & SiCepat, statistik hari ini, statistik per slot.
class RejectMenuScreen extends StatelessWidget {
  const RejectMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final r = state.reject;
    final today = todayIso();

    final spxTrips = r.trips.where((t) => t.courierType == 'spx' && t.date == today).toList();
    final spxTripIds = spxTrips.map((t) => t.id).toSet();
    final spxSmus = r.smus.where((s) => spxTripIds.contains(s.tripId)).length;
    final spxTos = r.tos
        .where((t) => r.smus.any((s) => s.id == t.smuId && spxTripIds.contains(s.tripId)))
        .length;
    final spxPkgs = r.packages.where((p) => spxTripIds.contains(p.tripId)).toList();
    final spxPcs = spxPkgs.fold<int>(0, (a, p) => a + p.pcs);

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
                  title: 'SHOPEE EXPRESS',
                  subtitle: 'SPX',
                  color: kNavy,
                  icon: Icons.local_shipping,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SpxScreen()),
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
          const Text('Statistik Hari Ini — SPX', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: StatCard(label: 'Reject Hari Ini', value: '${spxTrips.length}')),
              Expanded(child: StatCard(label: 'Total PCS', value: '$spxPcs')),
              Expanded(child: StatCard(label: 'Total SMU', value: '$spxSmus')),
            ],
          ),
          Row(
            children: [
              Expanded(child: StatCard(label: 'Total TO', value: '$spxTos')),
              Expanded(child: StatCard(label: 'Total Resi', value: '${spxPkgs.length}')),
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
          const Text('Statistik per Slot SPX', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          ...List.generate(8, (i) {
            final slot = i + 1;
            final trips = r.trips.where((t) => t.courierType == 'spx' && t.slot == slot).toList();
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

/// Daftar 8 slot SPX.
class SpxScreen extends StatelessWidget {
  const SpxScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SPX — Pilih Slot')),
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
          MaterialPageRoute(builder: (_) => const AddRejectSpxScreen()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Reject'),
      ),
    );
  }
}

/// Form Tambah Reject SPX.
class AddRejectSpxScreen extends StatefulWidget {
  const AddRejectSpxScreen({super.key, this.slot});

  final int? slot;

  @override
  State<AddRejectSpxScreen> createState() => _AddRejectSpxScreenState();
}

class _AddRejectSpxScreenState extends State<AddRejectSpxScreen> {
  String _date = todayIso();
  int _slot = 1;
  final _title = TextEditingController();
  final _smu = TextEditingController();
  final _to = TextEditingController();
  final _resi = TextEditingController();
  final _tujuan = TextEditingController();
  final _keterangan = TextEditingController();
  final _pcs = TextEditingController(text: '1');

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
    _keterangan.dispose();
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
      courierType: 'spx',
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
      state.reject.packages.add(
        RejectPackage(
          id: newId(),
          toId: toId,
          tripId: trip.id,
          destination: _tujuan.text.trim(),
          resiNumber: _resi.text.trim(),
          pcs: int.tryParse(_pcs.text.trim()) ?? 1,
          description: _keterangan.text.trim(),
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
      appBar: AppBar(title: const Text('Tambah Reject — SPX')),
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
            _field(_resi, 'Nomor Resi', hint: 'cth. SPXID...'),
            _field(_tujuan, 'Tujuan', hint: 'cth. CGK, BTH, KNO, BTH, BTH'),
            _field(_keterangan, 'Keterangan', hint: 'cth. AEROSOL, BATERAI AKI, TUMBUHAN...'),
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

/// Detail satu slot SPX: statistik + hierarki Trip → SMU → TO → Resi.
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
        .where((t) => t.courierType == 'spx' && t.slot == widget.slot)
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
      appBar: AppBar(title: Text('SPX — SLOT ${widget.slot}')),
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
                      builder: (_) => AddRejectSpxScreen(slot: widget.slot),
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
    final trips = r.trips.where((t) => t.courierType == 'spx' && t.slot == slot).toList();
    final buf = StringBuffer('LAPORAN REJECT SPX — SLOT $slot\n');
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
            buf.writeln('    Resi: ${p.resiNumber} — ${p.pcs} PCS — ${p.description}');
          }
        }
      }
      final direct = r.packages.where((p) => p.tripId == trip.id && p.toId == null);
      for (final p in direct) {
        buf.writeln('Resi: ${p.resiNumber} — ${p.pcs} PCS — ${p.description}');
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
        .where((t) => t.courierType == 'spx' && t.slot == slot)
        .toList();
    if (trips.isEmpty) {
      showSnack(context, 'Buat reject dulu di slot ini sebelum Scan Cepat.', error: true);
      return;
    }
    final trip = trips.first;
    state.reject.packages.add(
      RejectPackage(
        id: newId(),
        tripId: trip.id,
        destination: '',
        resiNumber: code,
        pcs: 1,
        description: '',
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
      state.reject.packages.add(
        RejectPackage(
          id: newId(),
          tripId: trip.id,
          destination: '',
          resiNumber: resiC.text.trim(),
          pcs: int.tryParse(pcsC.text.trim()) ?? 1,
          description: ketC.text.trim(),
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
                    final pkg = RejectPackage(
                      id: newId(),
                      toId: to.id,
                      tripId: r.smus.firstWhere((s) => s.id == to.smuId).tripId,
                      destination: '',
                      resiNumber: resiC.text.trim(),
                      pcs: 1,
                      description: '',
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
          if (pkg.destination.isNotEmpty) pkg.destination,
          if (pkg.description.isNotEmpty) pkg.description,
        ].join(' • '),
      ),
      trailing: IconButton(
        icon: const Icon(Icons.delete, size: 20, color: kRed),
        onPressed: () async {
          final ok = await confirmDialog(context, title: 'Hapus Resi?', message: 'Resi ${pkg.resiNumber} akan dihapus.');
          if (ok) {
            state.reject.packages.removeWhere((p) => p.id == pkg.id);
            await state.saveReject();
          }
        },
      ),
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
class _QuickScanDialog extends StatefulWidget {
  const _QuickScanDialog();

  @override
  State<_QuickScanDialog> createState() => _QuickScanDialogState();
}

class _QuickScanDialogState extends State<_QuickScanDialog> {
  final _controller = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
  bool _done = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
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
              child: MobileScanner(
                controller: _controller,
                onDetect: (capture) {
                  if (_done) return;
                  if (capture.barcodes.isEmpty) return;
                  final value = capture.barcodes.first.rawValue;
                  if (value != null && value.isNotEmpty) {
                    _done = true;
                    Navigator.pop(context, value);
                  }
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
}

/// Form Tambah Reject SiCepat (lebih sederhana dari SPX).
class AddRejectSicepatScreen extends StatefulWidget {
  const AddRejectSicepatScreen({super.key});

  @override
  State<AddRejectSicepatScreen> createState() => _AddRejectSicepatScreenState();
}

class _AddRejectSicepatScreenState extends State<AddRejectSicepatScreen> {
  String _date = todayIso();
  final _tujuan = TextEditingController();
  final _resi = TextEditingController();
  final _pcs = TextEditingController(text: '1');
  final _keterangan = TextEditingController();

  @override
  void dispose() {
    _tujuan.dispose();
    _resi.dispose();
    _pcs.dispose();
    _keterangan.dispose();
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
    state.reject.packages.add(
      RejectPackage(
        id: newId(),
        tripId: trip.id,
        destination: _tujuan.text.trim(),
        resiNumber: _resi.text.trim(),
        pcs: int.tryParse(_pcs.text.trim()) ?? 1,
        description: _keterangan.text.trim(),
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
            _field(_keterangan, 'Keterangan'),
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

  Widget _field(TextEditingController c, String label, {TextInputType? keyboard}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        keyboardType: keyboard,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      ),
    );
  }
}
