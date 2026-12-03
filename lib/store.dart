import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'models.dart';
import 'sound.dart';

const _kSessionFile = 'scanflow_session.json';
const _kRejectFile = 'scanflow_reject.json';
const _kSicepatHistoryFile = 'scanflow_sicepat_history.json';
const _kSettingsVoice = 'voice_enabled';
const _kSettingsSound = 'sound_enabled';
const _kSettingsVibration = 'vibration_enabled';
const _kSettingsKeepScreenOn = 'keep_screen_on';

/// State aplikasi: sesi scan, data reject, pengaturan suara.
/// Semua data tersimpan LOKAL di perangkat (tanpa login, tanpa server).
class AppState extends ChangeNotifier {
  AppState() : sound = SoundService();

  final SoundService sound;

  ScanSessionData? session;
  RejectData reject = RejectData.empty();

  /// Sesi Bersama yang dibuat di perangkat ini (kode -> nama file).
  List<String> mySessionCodes = [];

  /// Kode sesi yang sedang dipantau sebagai Monitor ('' = bukan monitor).
  String monitorCode = '';

  /// Riwayat export reject SiCepat (perintah 5/6), terbaru dulu.
  List<SicepatExportRecord> sicepatHistory = [];

  /// Hasil scan terakhir (untuk kartu COCOK / TIDAK COCOK).
  MatchResult? lastResult;
  DateTime? lastScanAt;

  /// Grup target yang dipilih di tab Scan (null = Semua Grup).
  /// Tidak disimpan ke file sesi; direset saat upload baru / clear.
  String? targetGroup;

  /// Item-item dalam grup target yang sedang dipilih (semua bila null).
  List<ScanItem> get targetItems =>
      session == null ? [] : itemsInTargetGroup(session!, targetGroup);

  void setTargetGroup(String? value) {
    if (targetGroup == value) return;
    targetGroup = value;
    notifyListeners();
  }

  bool loaded = false;

  // -- Pengaturan suara (tiga saklar terpisah) ---------------------------
  bool get voiceEnabled => sound.voiceEnabled;
  bool get beepEnabled => sound.soundEnabled;
  bool get vibrationEnabled => sound.vibrationEnabled;

  /// Layar selalu hidup selama aplikasi dibuka (FLAG_KEEP_SCREEN_ON).
  /// Default: aktif. Dilepas otomatis saat aplikasi dijeda/ditutup.
  bool keepScreenOn = true;

  Future<void> setKeepScreenOn(bool v) async {
    keepScreenOn = v;
    (await SharedPreferences.getInstance()).setBool(_kSettingsKeepScreenOn, v);
    await WakelockPlus.toggle(enable: v);
    notifyListeners();
  }

  Future<void> setVoiceEnabled(bool v) async {
    sound.voiceEnabled = v;
    (await SharedPreferences.getInstance()).setBool(_kSettingsVoice, v);
    notifyListeners();
  }

  Future<void> setBeepEnabled(bool v) async {
    sound.soundEnabled = v;
    (await SharedPreferences.getInstance()).setBool(_kSettingsSound, v);
    notifyListeners();
  }

  Future<void> setVibrationEnabled(bool v) async {
    sound.vibrationEnabled = v;
    (await SharedPreferences.getInstance()).setBool(_kSettingsVibration, v);
    notifyListeners();
  }

  // -- Muat / simpan -------------------------------------------------------
  Future<File> _file(String name) async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$name');
  }

  Future<void> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    sound.voiceEnabled = prefs.getBool(_kSettingsVoice) ?? true;
    sound.soundEnabled = prefs.getBool(_kSettingsSound) ?? true;
    sound.vibrationEnabled = prefs.getBool(_kSettingsVibration) ?? true;
    keepScreenOn = prefs.getBool(_kSettingsKeepScreenOn) ?? true;
    // Aktifkan FLAG_KEEP_SCREEN_ON selama aplikasi di foreground.
    await WakelockPlus.toggle(enable: keepScreenOn);

    try {
      final f = await _file(_kSessionFile);
      if (await f.exists()) {
        session = sessionFromJson(await f.readAsString());
      }
    } catch (_) {}

    try {
      final f = await _file(_kRejectFile);
      if (await f.exists()) {
        reject = RejectData.fromJson(
          jsonDecode(await f.readAsString()) as Map<String, dynamic>,
        );
      }
    } catch (_) {}

    try {
      final f = await _file(_kSicepatHistoryFile);
      if (await f.exists()) {
        final raw = jsonDecode(await f.readAsString()) as List;
        sicepatHistory = raw
            .map((e) => SicepatExportRecord.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}

    mySessionCodes = session == null ? [] : [session!.sessionCode];
    loaded = true;
    notifyListeners();
  }

  Future<void> _saveSession() async {
    if (session == null) return;
    try {
      final f = await _file(_kSessionFile);
      await f.writeAsString(sessionToJson(session!));
    } catch (_) {}
  }

  Future<void> _saveReject() async {
    try {
      final f = await _file(_kRejectFile);
      await f.writeAsString(jsonEncode(reject.toJson()));
    } catch (_) {}
  }

  /// Simpan satu catatan riwayat export SiCepat (perintah 5/6).
  Future<void> addSicepatExport(SicepatExportRecord record) async {
    sicepatHistory.insert(0, record);
    try {
      final f = await _file(_kSicepatHistoryFile);
      await f.writeAsString(
        jsonEncode(sicepatHistory.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
    notifyListeners();
  }

  /// Hapus seluruh riwayat export SiCepat.
  Future<void> clearSicepatHistory() async {
    sicepatHistory = [];
    try {
      final f = await _file(_kSicepatHistoryFile);
      if (await f.exists()) await f.delete();
    } catch (_) {}
    notifyListeners();
  }

  // -- Sesi scan ------------------------------------------------------------
  /// Upload baru menggantikan data & hasil scan sebelumnya (seperti web).
  Future<void> setSession(ScanSessionData s) async {
    session = s;
    lastResult = null;
    targetGroup = null;
    mySessionCodes = [s.sessionCode];
    monitorCode = '';
    await _saveSession();
    notifyListeners();
  }

  Future<void> clearSession() async {
    session = null;
    lastResult = null;
    targetGroup = null;
    mySessionCodes = [];
    monitorCode = '';
    try {
      final f = await _file(_kSessionFile);
      if (await f.exists()) await f.delete();
    } catch (_) {}
    notifyListeners();
  }

  /// Proses satu kode hasil scan (kamera / manual).
  /// Mengembalikan hasil pencocokan; bunyi/voice/getar dibunyikan di sini.
  Future<MatchResult> processScan(String code) async {
    final s = session;
    if (s == null) return MatchResult(code: code);
    final result = matchCode(s, code, targetGroup: targetGroup);
    lastResult = result;
    lastScanAt = DateTime.now();

    if (result.item == null) {
      // TIDAK COCOK: voice "salah bang" + bunyi rendah + getar ringan.
      await sound.playNoMatch();
    } else if (result.alreadyScanned) {
      // DUPLIKAT: voice "sudah pernah scan" + getar ringan.
      await sound.playDuplicate();
    } else {
      result.item!.scanned = true;
      result.item!.scannedAt = DateTime.now().toIso8601String();
      // Catat batas spasi (Opsi B, perintah 14): hitung data valid yang
      // baru discan ini; bila mencapai interval, batas terbentuk.
      final idx = s.items.indexOf(result.item!);
      s.registerScanned(
        idx,
        parseWeight(result.item!.row['KG'] ?? result.item!.row['kg'] ?? ''),
      );
      // COCOK: beep tinggi + getar kuat.
      await sound.playMatch();
      await _saveSession();
    }
    notifyListeners();
    return result;
  }

  /// Hapus semua status scan, data tetap ada (tombol Reset di Hasil).
  /// Batas spasi yang sudah terbentuk ikut dihapus (scan dimulai dari awal).
  Future<void> resetScanStatus() async {
    final s = session;
    if (s == null) return;
    for (final item in s.items) {
      item.scanned = false;
      item.scannedAt = null;
      item.scannedBy = null;
    }
    s.resetSpasi();
    lastResult = null;
    await _saveSession();
    notifyListeners();
  }

  Future<void> setSpasiInterval(int n) async {
    final s = session;
    if (s == null) return;
    s.spasiInterval = n;
    await _saveSession();
    notifyListeners();
  }

  // -- Sesi Bersama (lokal, v1) ----------------------------------------------
  bool get isMonitor => monitorCode.isNotEmpty;

  /// Gabung sebagai monitor: hanya bisa memantau sesi yang ada di
  /// perangkat ini (v1 tanpa sinkronisasi antar perangkat).
  bool joinAsMonitor(String code) {
    final c = code.trim().toUpperCase();
    if (session != null && session!.sessionCode == c) {
      monitorCode = c;
      notifyListeners();
      return true;
    }
    return false;
  }

  void leaveMonitor() {
    monitorCode = '';
    notifyListeners();
  }

  // -- Reject -----------------------------------------------------------------
  Future<void> saveReject() async {
    await _saveReject();
    notifyListeners();
  }

  void deleteTripCascade(String tripId) {
    final toIds = reject.tos.where((t) => reject.smus.any((s) => s.tripId == tripId && s.id == t.smuId)).map((t) => t.id).toSet();
    reject.packages.removeWhere((p) => p.tripId == tripId || toIds.contains(p.toId));
    reject.tos.removeWhere((t) => toIds.contains(t.id));
    reject.smus.removeWhere((s) => s.tripId == tripId);
    reject.trips.removeWhere((t) => t.id == tripId);
  }
}
