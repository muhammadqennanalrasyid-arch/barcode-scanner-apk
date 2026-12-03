import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../main.dart';
import '../store.dart';

/// Pengaturan: voice (TTS), beep, getar, dan layar selalu hidup —
/// masing-masing bisa dihidupkan/dimatikan secara terpisah.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Suara & Getar', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Voice (Text-to-Speech)'),
                  subtitle: const Text(
                    'Mengucapkan "sudah pernah scan" saat duplikat dan '
                    '"salah bang" saat kode tidak cocok. Bahasa Indonesia (id-ID).',
                  ),
                  value: state.voiceEnabled,
                  activeThumbColor: kNavy,
                  onChanged: (v) => state.setVoiceEnabled(v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Bunyi Beep'),
                  subtitle: const Text(
                    'Beep tinggi saat COCOK, bunyi rendah & pendek saat TIDAK COCOK. '
                    'Nada dibuat sendiri (sinus murni), bukan rekaman.',
                  ),
                  value: state.beepEnabled,
                  activeThumbColor: kNavy,
                  onChanged: (v) => state.setBeepEnabled(v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Getar'),
                  subtitle: const Text(
                    'Getar kuat saat COCOK, getar ringan saat duplikat / tidak cocok.',
                  ),
                  value: state.vibrationEnabled,
                  activeThumbColor: kNavy,
                  onChanged: (v) => state.setVibrationEnabled(v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text('Layar', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Card(
            child: SwitchListTile(
              title: const Text('Layar selalu hidup'),
              subtitle: const Text(
                'Layar HP tidak mati/redup sendiri selama aplikasi ini dibuka '
                '(mis. saat menunggu scan). Otomatis dilepas saat aplikasi '
                'ditutup atau berpindah ke aplikasi lain, supaya baterai hemat.',
              ),
              value: state.keepScreenOn,
              activeThumbColor: kNavy,
              onChanged: (v) => state.setKeepScreenOn(v),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Tentang', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('ADEK HARIANTO — Barcode Scanner',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  SizedBox(height: 4),
                  Text('Versi 1.0.0 (v1)'),
                  SizedBox(height: 4),
                  Text(
                    'Semua data tersimpan lokal di perangkat. Tidak perlu login. '
                    'Sesi Bersama dan chat antar perangkat belum tersedia di v1.',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
