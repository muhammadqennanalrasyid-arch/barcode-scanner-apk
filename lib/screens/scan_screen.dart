import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../main.dart';
import '../models.dart';
import '../store.dart';

/// Tab Scan: kamera barcode + input manual + kartu hasil COCOK/TIDAK COCOK.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  /// Controller dibuat SEKALI seumur layar, dengan autoStart: false.
  /// Penyebab bug kamera v1.0.2: controller dibuat dengan autoStart default
  /// (true) sehingga widget MobileScanner langsung memanggil start() sendiri
  /// saat dibangun, lalu _startCamera() memanggil start() lagi selagi
  /// controller masih initializing -> MobileScannerException
  /// (controllerInitializing). Dengan autoStart: false, start() hanya
  /// dipanggil SATU kali dari _startCamera() dengan guard _starting.
  late final MobileScannerController _controller;
  bool _scanning = false;
  bool _starting = false;
  bool _stopRequested = false;
  bool _processing = false;
  String _lastCode = '';
  DateTime _lastCodeAt = DateTime.fromMillisecondsSinceEpoch(0);
  final _manualController = TextEditingController();
  final List<MatchResult> _recent = [];

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      autoStart: false,
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
    );
  }

  @override
  void dispose() {
    // Controller menangani sendiri start yang masih berjalan (pending start
    // melepas sesi kamera saat dispose), jadi aman dipanggil tanpa await.
    unawaited(_controller.dispose());
    _manualController.dispose();
    super.dispose();
  }

  Future<void> _startCamera() async {
    if (_starting) return; // start sudah berjalan, jangan panggil lagi
    if (_controller.value.isRunning) {
      if (mounted) setState(() => _scanning = true);
      return;
    }
    if (_controller.value.isStarting) return;
    _starting = true;
    _stopRequested = false;
    if (mounted) setState(() => _scanning = true);
    try {
      // Satu-satunya pemanggilan start(): widget MobileScanner tidak
      // memanggilnya sendiri karena autoStart: false.
      await _controller.start();
    } on MobileScannerException catch (e) {
      if (!mounted) return;
      if (e.errorCode == MobileScannerErrorCode.permissionDenied) {
        showSnack(
          context,
          'Izin kamera ditolak. Aktifkan izin Kamera untuk aplikasi ini di '
          'Pengaturan HP, lalu tekan Mulai Scan lagi.',
          error: true,
        );
      } else {
        showSnack(
          context,
          'Kamera tidak bisa dibuka: ${e.errorDetails?.message ?? e}',
          error: true,
        );
      }
    } catch (e) {
      if (!mounted) return;
      showSnack(context, 'Kamera tidak bisa dibuka: $e', error: true);
    } finally {
      _starting = false;
      if (_stopRequested) {
        // Pengguna menekan Hentikan selagi start berjalan.
        _stopRequested = false;
        await _stopCamera();
      } else if (mounted) {
        setState(() => _scanning = _controller.value.isRunning);
      }
    }
  }

  Future<void> _stopCamera() async {
    if (_starting) {
      // Start masih berjalan: jangan panggil stop() sekarang (bisa bentrok
      // dengan start yang sedang memegang sesi kamera); minta berhenti
      // begitu start selesai.
      _stopRequested = true;
      if (mounted) setState(() => _scanning = false);
      return;
    }
    try {
      await _controller.stop();
    } catch (_) {}
    if (mounted) setState(() => _scanning = false);
  }

  Future<void> _handleCode(String code) async {
    if (code.isEmpty || _processing) return;
    // Abaikan deteksi ganda dari kamera dalam 2 detik untuk kode yang sama.
    final now = DateTime.now();
    if (code == _lastCode && now.difference(_lastCodeAt).inMilliseconds < 2000) {
      return;
    }
    _lastCode = code;
    _lastCodeAt = now;
    _processing = true;
    final state = context.read<AppState>();
    final result = await state.processScan(code);
    _processing = false;
    if (!mounted) return;
    setState(() {
      _recent.insert(0, result);
      if (_recent.length > 5) _recent.removeLast();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final session = state.session;
    final last = state.lastResult;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (session == null)
            Card(
              color: const Color(0xFFFFF3E0),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: const [
                    Icon(Icons.warning_amber_rounded, color: kOrange, size: 36),
                    SizedBox(height: 8),
                    Text(
                      'Pastikan data sudah diupload dulu',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Buka tab Upload dan pilih file Excel/CSV sebelum mulai scan.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          else ...[
            _CounterCard(session: session, targetGroup: state.targetGroup),
            const SizedBox(height: 12),
            _TargetGroupCard(
              groups: targetGroups(session),
              selected: state.targetGroup,
              onChanged: state.setTargetGroup,
            ),
            const SizedBox(height: 12),
            _CameraBox(
              scanning: _scanning,
              controller: _controller,
              onDetect: (code) => _handleCode(code),
              onStart: _startCamera,
              onStop: _stopCamera,
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Input Manual',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _manualController,
                            textCapitalization: TextCapitalization.characters,
                            decoration: const InputDecoration(
                              hintText: 'Masukkan kode secara manual…',
                              border: OutlineInputBorder(),
                            ),
                            onSubmitted: (_) => _submitManual(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: _submitManual,
                          child: const Text('Cek'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (last != null) _ResultCard(result: last),
            if (_recent.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('Scan Terbaru', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 6),
              ..._recent.map(
                (r) => Card(
                  child: ListTile(
                    leading: Icon(
                      r.matched ? Icons.check_circle : Icons.cancel,
                      color: r.matched ? kGreen : kRed,
                    ),
                    title: Text(r.code, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      r.matched
                          ? (r.alreadyScanned ? 'Duplikat — sudah pernah scan' : 'COCOK')
                          : 'TIDAK COCOK',
                    ),
                    trailing: r.matched && r.item!.scannedAt != null
                        ? Text(formatDateTime(r.item!.scannedAt), style: const TextStyle(fontSize: 12))
                        : null,
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  void _submitManual() {
    final code = _manualController.text;
    if (code.isEmpty) return;
    _manualController.clear();
    _handleCode(code);
  }
}

class _CounterCard extends StatelessWidget {
  const _CounterCard({required this.session, required this.targetGroup});

  final ScanSessionData session;

  /// Grup target yang dipilih (null = Semua Grup). Counter menampilkan
  /// progres HANYA dalam grup target itu.
  final String? targetGroup;

  @override
  Widget build(BuildContext context) {
    final items = itemsInTargetGroup(session, targetGroup);
    final total = items.length;
    final scanned = items.where((e) => e.scanned).length;
    final progress = total == 0 ? 0.0 : scanned / total;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$scanned dari $total data',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: kNavy),
                  ),
                  const SizedBox(height: 4),
                  LinearProgressIndicator(
                    value: progress,
                    backgroundColor: Colors.grey.shade300,
                    color: kGreen,
                    minHeight: 8,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${(progress * 100).toStringAsFixed(0)}% selesai • ${session.fileName}'
                    '${targetGroup == null ? '' : ' • Grup $targetGroup'}',
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dropdown "Pilih Group Target" di atas kotak kamera (seperti web).
/// "Semua Grup" (default) + daftar nilai target unik terurut; bila satu
/// target dipilih, pencocokan (kamera & manual) hanya berlaku untuk item
/// di grup itu (lihat AppState.targetGroup + matchCode).
class _TargetGroupCard extends StatelessWidget {
  const _TargetGroupCard({
    required this.groups,
    required this.selected,
    required this.onChanged,
  });

  final List<String> groups;
  final String? selected;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFFFFF8E1),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.layers, color: kOrange),
                SizedBox(width: 8),
                Text(
                  'Pilih Group Target',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: kNavy),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // DropdownButton biasa (bukan FormField): nilai `value`-nya
            // reaktif terhadap perubahan state (mis. reset saat upload baru),
            // sedangkan DropdownButtonFormField.value sudah deprecated dan
            // initialValue-nya tidak ikut berubah bila state berubah.
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.grey.shade400),
                borderRadius: BorderRadius.circular(4),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: DropdownButton<String?>(
                value: selected,
                isExpanded: true,
                underline: const SizedBox.shrink(),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Semua Grup'),
                  ),
                  ...groups.map(
                    (g) => DropdownMenuItem<String?>(value: g, child: Text(g)),
                  ),
                ],
                onChanged: onChanged,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraBox extends StatelessWidget {
  const _CameraBox({
    required this.scanning,
    required this.controller,
    required this.onDetect,
    required this.onStart,
    required this.onStop,
  });

  final bool scanning;
  final MobileScannerController controller;
  final void Function(String code) onDetect;
  final VoidCallback onStart;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              height: 280,
              decoration: BoxDecoration(
                color: kNavy,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kYellow, width: 3),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (scanning)
                      MobileScanner(
                        controller: controller,
                        onDetect: (capture) {
                          final barcodes = capture.barcodes;
                          if (barcodes.isEmpty) return;
                          final value = barcodes.first.rawValue;
                          if (value != null && value.isNotEmpty) onDetect(value);
                        },
                      )
                    else
                      const Center(
                        child: Text(
                          'Kamera belum aktif',
                          style: TextStyle(color: Colors.white70, fontSize: 16),
                        ),
                      ),
                    // Bingkai sudut kuning (ala pemindai).
                    IgnorePointer(
                      child: CustomPaint(painter: _CornerPainter()),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: scanning ? onStop : onStart,
                icon: Icon(scanning ? Icons.stop : Icons.play_arrow),
                label: Text(scanning ? 'Hentikan Scan' : 'Mulai Scan'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: scanning ? kRed : kYellow,
                  foregroundColor: scanning ? Colors.white : Colors.black,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Sudut-sudut kuning di atas area kamera.
class _CornerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = kYellow
      ..strokeWidth = 5
      ..style = PaintingStyle.stroke;
    const len = 34.0;
    const inset = 12.0;
    final paths = <Path>[
      Path()..moveTo(inset, inset + len)..lineTo(inset, inset)..lineTo(inset + len, inset),
      Path()
        ..moveTo(size.width - inset - len, inset)
        ..lineTo(size.width - inset, inset)
        ..lineTo(size.width - inset, inset + len),
      Path()
        ..moveTo(inset, size.height - inset - len)
        ..lineTo(inset, size.height - inset)
        ..lineTo(inset + len, size.height - inset),
      Path()
        ..moveTo(size.width - inset - len, size.height - inset)
        ..lineTo(size.width - inset, size.height - inset)
        ..lineTo(size.width - inset, size.height - inset - len),
    ];
    for (final p in paths) {
      canvas.drawPath(p, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result});

  final MatchResult result;

  @override
  Widget build(BuildContext context) {
    final matched = result.matched;
    final duplicate = result.alreadyScanned;
    final color = matched ? kGreen : kRed;
    return Card(
      color: matched ? const Color(0xFFE8F5E9) : const Color(0xFFFDECEA),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(matched ? Icons.check_circle : Icons.cancel, color: color, size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    matched
                        ? (duplicate ? 'SUDAH PERNAH SCAN' : 'COCOK')
                        : 'TIDAK COCOK',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              matched
                  ? (duplicate
                      ? 'Kode ini sudah pernah discan sebelumnya.'
                      : 'Item ini ditemukan dalam data yang diupload.')
                  : 'Kode tidak ditemukan dalam data yang diupload.',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            Text(
              'Kode: ${result.code}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            if (matched) ...[
              const SizedBox(height: 10),
              const Divider(),
              ...result.item!.row.entries.map(
                (e) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 130,
                        child: Text(e.key, style: const TextStyle(color: Colors.black54)),
                      ),
                      Expanded(
                        child: Text(e.value, style: const TextStyle(fontWeight: FontWeight.w500)),
                      ),
                    ],
                  ),
                ),
              ),
              if (result.item!.scannedAt != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Discan: ${formatDateTime(result.item!.scannedAt)}',
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
