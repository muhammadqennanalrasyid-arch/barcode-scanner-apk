import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Layanan bunyi, getar & voice (Text-to-Speech Bahasa Indonesia).
///
/// BEEP — dibuat sendiri dari nada sinus murni (file WAV di assets/sounds/,
/// digenerate dengan Python — bukan rekaman atau file berlisensi orang lain):
///   - COCOK       : 1568 Hz, 150 ms (nada tinggi, beep scanner klasik)
///   - TIDAK COCOK :  311 Hz,  90 ms (lebih rendah & lebih pendek,
///                     supaya langsung terasa bedanya)
///
/// VOICE — Android TextToSpeech, locale id-ID, tanpa file audio eksternal
/// dan tanpa suara rekaman orang lain. Ucapan persis sesuai spesifikasi:
///   - Duplikat (kode sudah pernah discan) : "sudah pernah scan"
///   - Tidak cocok (kode tidak ada di data) : "salah bang"
///
/// Tiga pengaturan terpisah (disimpan di SharedPreferences, diatur di
/// Pengaturan): voiceEnabled, soundEnabled (beep), vibrationEnabled.
class SoundService {
  SoundService()
      : _player = AudioPlayer(),
        _tts = FlutterTts() {
    _initTts();
  }

  final AudioPlayer _player;
  final FlutterTts _tts;

  /// Voice (TTS Bahasa Indonesia) aktif / mati.
  bool voiceEnabled = true;

  /// Bunyi beep aktif / mati.
  bool soundEnabled = true;

  /// Getar aktif / mati.
  bool vibrationEnabled = true;

  Future<void> _initTts() async {
    try {
      await _tts.setLanguage('id-ID');
      await _tts.setSpeechRate(1.0);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
    } catch (_) {
      // Bila locale id-ID tidak tersedia, TTS tetap mencoba bahasa default.
    }
  }

  /// Ucapkan teks via TTS. Ucapan sebelumnya DIBATALKAN dulu supaya voice
  /// tidak bertumpuk saat scan beruntun cepat. Tidak menunggu ucapan
  /// selesai (fire-and-forget) supaya scan berikutnya tidak terhalang.
  Future<void> _speak(String text) async {
    if (!voiceEnabled) return;
    try {
      await _tts.stop(); // batalkan ucapan sebelumnya
      await _tts.speak(text);
    } catch (_) {
      // Abaikan kegagalan TTS — scan tetap jalan.
    }
  }

  Future<void> _playBeep(String asset) async {
    if (!soundEnabled) return;
    try {
      await _player.stop();
      await _player.play(AssetSource(asset));
    } catch (_) {
      // Abaikan kegagalan audio — scan tetap jalan.
    }
  }

  Future<void> _vibrate(Impact impact) async {
    if (!vibrationEnabled) return;
    try {
      switch (impact) {
        case Impact.heavy:
          await HapticFeedback.heavyImpact();
        case Impact.light:
          await HapticFeedback.lightImpact();
      }
    } catch (_) {}
  }

  /// COCOK (baru pertama kali): beep tinggi + getar kuat.
  Future<void> playMatch() async {
    await _vibrate(Impact.heavy);
    await _playBeep('sounds/beep_match.wav');
  }

  /// DUPLIKAT (kode sudah pernah discan): voice "sudah pernah scan"
  /// + getar ringan. Tanpa beep cocok, supaya langsung terasa bedanya.
  Future<void> playDuplicate() async {
    await _vibrate(Impact.light);
    await _speak('sudah pernah scan');
  }

  /// TIDAK COCOK (kode tidak ada di data): voice "salah bang"
  /// + bunyi rendah & pendek + getar ringan.
  Future<void> playNoMatch() async {
    await _vibrate(Impact.light);
    await _playBeep('sounds/beep_nomatch.wav');
    await _speak('salah bang');
  }

  /// Hentikan semua bunyi/voice yang sedang berjalan (mis. saat keluar
  /// dari layar Scan).
  Future<void> stopAll() async {
    try {
      await _tts.stop();
    } catch (_) {}
    try {
      await _player.stop();
    } catch (_) {}
  }

  void dispose() {
    _player.dispose();
    _tts.stop();
  }
}

enum Impact { heavy, light }
