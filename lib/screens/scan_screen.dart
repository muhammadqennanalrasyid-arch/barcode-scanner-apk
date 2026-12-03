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
  MobileScannerController? _controller;
  bool _scanning = false;
  bool _processing = false;
  String _lastCode = '';
  DateTime _lastCodeAt = DateTime.fromMillisecondsSinceEpoch(0);
  final _manualController = TextEditingController();
  final List<MatchResult> _recent = [];

  @override
  void dispose() {
    _controller?.dispose();
    _manualController.dispose();
    super.dispose();
  }

  Future<void> _startCamera() async {
    final controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
    );
    setState(() {
      _controller = controller;
      _scanning = true;
    });
    try {
      await controller.start();
    } catch (e) {
      if (!mounted) return;
      setState(() => _scanning = false);
      showSnack(context, 'Kamera tidak bisa dibuka: $e', error: true);
    }
  }

  Future<void> _stopCamera() async {
    try {
      await _controller?.stop();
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
            _CounterCard(session: session),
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
  const _CounterCard({required this.session});

  final ScanSessionData session;

  @override
  Widget build(BuildContext context) {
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
                    '${session.scannedCount} dari ${session.total} data',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: kNavy),
                  ),
                  const SizedBox(height: 4),
                  LinearProgressIndicator(
                    value: session.progress,
                    backgroundColor: Colors.grey.shade300,
                    color: kGreen,
                    minHeight: 8,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${(session.progress * 100).toStringAsFixed(0)}% selesai • ${session.fileName}',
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

class _CameraBox extends StatelessWidget {
  const _CameraBox({
    required this.scanning,
    required this.controller,
    required this.onDetect,
    required this.onStart,
    required this.onStop,
  });

  final bool scanning;
  final MobileScannerController? controller;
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
                    if (scanning && controller != null)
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
