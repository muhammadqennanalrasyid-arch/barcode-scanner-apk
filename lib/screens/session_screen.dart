import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../main.dart';
import '../models.dart';
import '../store.dart';

/// Tab Sesi Bersama (v1: lokal di perangkat ini saja — tanpa sinkronisasi
/// antar perangkat dan tanpa chat, sesuai batasan v1).
class SessionScreen extends StatefulWidget {
  const SessionScreen({super.key});

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen> {
  final _codeController = TextEditingController();

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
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
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Sesi Bersama', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  SizedBox(height: 4),
                  Text(
                    'Gunakan dua perangkat secara bersamaan — satu perangkat untuk scan, '
                    'satu lagi untuk memantau hasil secara real-time.',
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Catatan v1: di APK ini sesi hanya tersimpan di perangkat ini. '
                    'Sinkronisasi antar perangkat (real-time) dan chat sesi belum tersedia.',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (session == null)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Upload data dulu di tab Upload untuk membuat sesi.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else ...[
            Card(
              color: const Color(0xFFE3F2FD),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Sesi Anda (Eksekutor)',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 8),
                    const Text('KODE SESI', style: TextStyle(color: Colors.black54)),
                    Text(
                      session.sessionCode,
                      style: const TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 6,
                        color: kNavy,
                      ),
                    ),
                    Text('File: ${session.fileName}'),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: session.progress,
                      backgroundColor: Colors.grey.shade300,
                      color: kGreen,
                      minHeight: 8,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${session.scannedCount} dari ${session.total} data sudah discan '
                      '(${(session.progress * 100).toStringAsFixed(0)}%)',
                    ),
                    if (session.latestScanned != null)
                      Text(
                        'Scan terbaru: ${session.latestScanned!.code} • '
                        '${formatDateTime(session.latestScanned!.scannedAt)}',
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Gabung sebagai Monitor',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 4),
                    const Text(
                      'Masukkan kode sesi 6 karakter untuk memantau hasil (hanya sesi '
                      'di perangkat ini).',
                      style: TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _codeController,
                            textCapitalization: TextCapitalization.characters,
                            maxLength: 6,
                            decoration: const InputDecoration(
                              hintText: 'KODE SESI',
                              border: OutlineInputBorder(),
                              counterText: '',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: kOrange, foregroundColor: Colors.white),
                          onPressed: () {
                            final ok = state.joinAsMonitor(_codeController.text);
                            if (ok) {
                              showSnack(context, 'Bergabung sebagai Monitor sesi ${_codeController.text.toUpperCase()}.');
                            } else {
                              showSnack(
                                context,
                                'Sesi tidak ditemukan di perangkat ini. Di v1, sesi hanya tersimpan di perangkat pembuatnya.',
                                error: true,
                              );
                            }
                          },
                          child: const Text('Gabung'),
                        ),
                      ],
                    ),
                    if (state.isMonitor) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.visibility, color: kTeal),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Anda memantau sesi ${state.monitorCode} (hanya lihat).',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                          TextButton(
                            onPressed: state.leaveMonitor,
                            child: const Text('Keluar'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Text('Spasi kelompok: '),
                          Switch(
                            value: session.spasiInterval > 0,
                            onChanged: (v) {
                              state.setSpasiInterval(v ? 2 : 0);
                            },
                          ),
                          Text(session.spasiInterval > 0 ? 'Aktif (${session.spasiInterval})' : 'Mati'),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
