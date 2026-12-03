import 'dart:convert';
import 'dart:math';

/// ---------------------------------------------------------------------------
/// Model data Scan (meniru aplikasi web ScanFlow / ADEK HARIANTO)
/// ---------------------------------------------------------------------------

/// Satu batas spasi (Opsi B, perintah 14): setelah item ke-[afterIndex]
/// disisipkan 1 baris kosong, dan baris kosong itu membawa [totalKg] =
/// jumlah KG dari [size] data valid yang membentuk kelompok itu.
/// [size] = jumlah data valid pembentuk kelompok (dipakai saat batas
/// dicatat; di export selalu hanya 1 baris kosong per kelompok, bukan
/// [size] baris — perintah pengguna 4 Des 2026).
/// Batas DICATAT saat scan berlangsung (lihat
/// ScanSessionData.registerScanned), bukan dihitung ulang dari awal tiap
/// export — jadi bila pengaturan jumlah data per kelompok diubah, batas
/// lama tetap di posisi semula dan penghitungan baru mulai dari batas
/// terakhir yang sudah terbentuk.
class SpasiBreak {
  const SpasiBreak({
    required this.afterIndex,
    required this.size,
    required this.totalKg,
  });

  /// Indeks item (di session.items) yang menjadi akhir kelompok.
  final int afterIndex;

  /// Jumlah baris kosong yang disisipkan (= interval saat batas terbentuk).
  /// DIPAKAI sebagai jumlah data valid pembentuk kelompok; di export
  /// selalu hanya 1 baris kosong per kelompok (perintah 4 Des 2026).
  final int size;

  /// Jumlah KG dari data valid yang membentuk kelompok ini.
  final double totalKg;

  Map<String, dynamic> toJson() => {
        'afterIndex': afterIndex,
        'size': size,
        'totalKg': totalKg,
      };

  factory SpasiBreak.fromJson(Map<String, dynamic> j) => SpasiBreak(
        afterIndex: (j['afterIndex'] as num?)?.toInt() ?? 0,
        size: (j['size'] as num?)?.toInt() ?? 0,
        totalKg: (j['totalKg'] as num?)?.toDouble() ?? 0,
      );
}

/// Satu baris data hasil upload Excel/CSV.
class ScanItem {
  ScanItem({
    required this.code,
    this.secondaryCode,
    required this.group,
    required this.row,
    this.scanned = false,
    this.scannedAt,
    this.scannedBy,
  });

  /// Nilai kolom kunci utama (mis. "TO NUMBER").
  final String code;

  /// Nilai kolom kunci kedua (opsional, mis. "LT Number" / resi).
  final String? secondaryCode;

  /// Kelompok baris (kolom "kelompok", bila ada).
  final String group;

  /// Seluruh isi baris: nama kolom -> nilai (string).
  final Map<String, String> row;

  bool scanned;
  String? scannedAt; // ISO 8601
  String? scannedBy;

  Map<String, dynamic> toJson() => {
        'code': code,
        'secondaryCode': secondaryCode,
        'group': group,
        'row': row,
        'scanned': scanned,
        'scannedAt': scannedAt,
        'scannedBy': scannedBy,
      };

  factory ScanItem.fromJson(Map<String, dynamic> j) => ScanItem(
        code: (j['code'] ?? '').toString(),
        secondaryCode: j['secondaryCode']?.toString(),
        group: (j['group'] ?? '').toString(),
        row: Map<String, String>.from(
          (j['row'] as Map? ?? {}).map((k, v) => MapEntry(k.toString(), v.toString())),
        ),
        scanned: j['scanned'] == true,
        scannedAt: j['scannedAt']?.toString(),
        scannedBy: j['scannedBy']?.toString(),
      );
}

/// Sesi data hasil upload (satu file Excel/CSV).
class ScanSessionData {
  ScanSessionData({
    required this.fileName,
    required this.primaryKey,
    this.secondaryKey,
    required this.columns,
    required this.items,
    this.spasiInterval = 0,
    required this.sessionCode,
    DateTime? createdAt,
    List<SpasiBreak>? spasiBreaks,
    this.spasiScannedSinceBreak = 0,
    this.spasiPendingKg = 0,
    List<int>? scanOrder,
  })  : createdAt = createdAt ?? DateTime.now(),
        spasiBreaks = spasiBreaks ?? [],
        scanOrder = scanOrder ?? [];

  final String fileName;
  final String primaryKey;
  final String? secondaryKey;
  final List<String> columns;
  final List<ScanItem> items;

  /// Spasi: 0 = mati; N = setiap N data valid dipisahkan 1 baris kosong
  /// di export (perintah 4 Des 2026; sebelumnya N baris kosong).
  int spasiInterval;

  /// Urutan scan: indeks item (di [items]) sesuai urutan pertama kali
  /// tiap item berhasil discan. Dipakai export supaya data yang sudah
  /// discan tampil di ATAS berurutan sesuai urutan scan (perintah
  /// 4 Des 2026), bukan urutan file. Disimpan di JSON sesi supaya tetap
  /// benar setelah aplikasi ditutup-dibuka. Dihapus saat Reset.
  final List<int> scanOrder;

  /// Item yang sudah discan, diurutkan sesuai urutan scan ([scanOrder]).
  /// Item yang sudah discan tapi tidak ada di [scanOrder] (mis. sesi
  /// lama sebelum fitur ini ada) diletakkan sesudahnya, urutan file.
  List<ScanItem> get scannedInScanOrder {
    final ordered = <ScanItem>[];
    final seen = <int>{};
    for (final idx in scanOrder) {
      if (idx < 0 || idx >= items.length || seen.contains(idx)) continue;
      seen.add(idx);
      if (items[idx].scanned) ordered.add(items[idx]);
    }
    for (var i = 0; i < items.length; i++) {
      if (items[i].scanned && !seen.contains(i)) ordered.add(items[i]);
    }
    return ordered;
  }

  /// Catat urutan scan satu item (dipanggil untuk scan baru, bukan
  /// duplikat). Bila item sudah tercatat, tidak ditambah dua kali.
  void recordScanOrder(int itemIndex) {
    if (!scanOrder.contains(itemIndex)) scanOrder.add(itemIndex);
  }

  /// Batas spasi yang sudah terbentuk saat scan berlangsung (Opsi B).
  /// Diurutkan berdasarkan afterIndex saat export.
  final List<SpasiBreak> spasiBreaks;

  /// Jumlah data valid yang discan sejak batas terakhir terbentuk.
  int spasiScannedSinceBreak;

  /// Jumlah KG data valid sejak batas terakhir terbentuk.
  double spasiPendingKg;

  /// Catat satu data valid yang baru discan (item ke-[itemIndex] dengan
  /// berat [kg]). Urutan scan selalu dicatat (walau spasi mati).
  /// Bila jumlah sejak batas terakhir mencapai [spasiInterval], bentuk
  /// batas baru setelah item ini. Dipanggil HANYA untuk scan baru
  /// (bukan duplikat). Bila interval diubah di tengah jalan, ambang
  /// yang dipakai adalah interval TERBARU — batas lama tetap tersimpan
  /// apa adanya (Opsi B).
  void registerScanned(int itemIndex, double kg) {
    recordScanOrder(itemIndex);
    if (spasiInterval <= 0) return;
    spasiScannedSinceBreak++;
    spasiPendingKg += kg;
    if (spasiScannedSinceBreak >= spasiInterval) {
      spasiBreaks.add(SpasiBreak(
        afterIndex: itemIndex,
        size: spasiInterval,
        totalKg: spasiPendingKg,
      ));
      spasiScannedSinceBreak = 0;
      spasiPendingKg = 0;
    }
  }

  /// Hapus semua batas spasi + hitungan berjalan + urutan scan
  /// (dipakai saat Reset).
  void resetSpasi() {
    spasiBreaks.clear();
    spasiScannedSinceBreak = 0;
    spasiPendingKg = 0;
    scanOrder.clear();
  }

  /// Kode sesi 6 karakter (untuk Sesi Bersama).
  final String sessionCode;
  final DateTime createdAt;

  int get total => items.length;
  int get scannedCount => items.where((e) => e.scanned).length;
  int get remaining => total - scannedCount;
  double get progress => total == 0 ? 0 : scannedCount / total;

  ScanItem? get latestScanned {
    final done = items.where((e) => e.scanned && e.scannedAt != null).toList();
    if (done.isEmpty) return null;
    done.sort((a, b) => b.scannedAt!.compareTo(a.scannedAt!));
    return done.first;
  }

  /// Total berat (kolom "KG", bila ada). Koma desimal Indonesia diterima.
  double get totalWeight => items.fold<double>(
      0, (sum, e) => sum + parseWeight(e.row['KG'] ?? e.row['kg'] ?? ''));

  Map<String, dynamic> toJson() => {
        'fileName': fileName,
        'primaryKey': primaryKey,
        'secondaryKey': secondaryKey,
        'columns': columns,
        'items': items.map((e) => e.toJson()).toList(),
        'spasiInterval': spasiInterval,
        'spasiBreaks': spasiBreaks.map((e) => e.toJson()).toList(),
        'spasiScannedSinceBreak': spasiScannedSinceBreak,
        'spasiPendingKg': spasiPendingKg,
        'scanOrder': scanOrder,
        'sessionCode': sessionCode,
        'createdAt': createdAt.toIso8601String(),
      };

  factory ScanSessionData.fromJson(Map<String, dynamic> j) => ScanSessionData(
        fileName: (j['fileName'] ?? '').toString(),
        primaryKey: (j['primaryKey'] ?? '').toString(),
        secondaryKey: j['secondaryKey']?.toString(),
        columns: List<String>.from((j['columns'] as List? ?? []).map((e) => e.toString())),
        items: List<ScanItem>.from(
          (j['items'] as List? ?? []).map((e) => ScanItem.fromJson(e as Map<String, dynamic>)),
        ),
        spasiInterval: (j['spasiInterval'] as num?)?.toInt() ?? 0,
        spasiBreaks: List<SpasiBreak>.from(
          (j['spasiBreaks'] as List? ?? []).map((e) => SpasiBreak.fromJson(e as Map<String, dynamic>)),
        ),
        spasiScannedSinceBreak: (j['spasiScannedSinceBreak'] as num?)?.toInt() ?? 0,
        spasiPendingKg: (j['spasiPendingKg'] as num?)?.toDouble() ?? 0,
        scanOrder: List<int>.from(
          ((j['scanOrder'] as List? ?? []).map((e) => (e as num).toInt())),
        ),
        sessionCode: (j['sessionCode'] ?? '').toString(),
        createdAt: DateTime.tryParse((j['createdAt'] ?? '').toString()) ?? DateTime.now(),
      );
}

/// Hasil sekali pencocokan kode hasil scan.
class MatchResult {
  const MatchResult({required this.code, this.item, this.alreadyScanned = false});

  final String code;
  final ScanItem? item;
  final bool alreadyScanned;

  bool get matched => item != null;
}

/// Pencocokan EXACT, case-sensitive, spasi ikut dihitung (seperti web).
/// Kunci utama dulu, lalu kunci kedua bila ada.
/// Bila [targetGroup] diisi, hanya item dalam grup target itu yang dicocokkan.
MatchResult matchCode(ScanSessionData session, String code, {String? targetGroup}) {
  final items = targetGroup == null
      ? session.items
      : session.items.where((e) => targetGroupOf(e) == targetGroup);
  for (final item in items) {
    if (item.code == code) {
      return MatchResult(code: code, item: item, alreadyScanned: item.scanned);
    }
  }
  if (session.secondaryKey != null) {
    for (final item in items) {
      if (item.secondaryCode != null && item.secondaryCode == code) {
        return MatchResult(code: code, item: item, alreadyScanned: item.scanned);
      }
    }
  }
  return MatchResult(code: code);
}

/// Nilai target grup sebuah item: kolom "kelompok" bila ada, kalau kosong
/// pakai kunci kedua (secondaryCode, mis. nomor LT). '' = tanpa kelompok.
/// Definisi ini dipakai bersama di dropdown Scan dan ringkasan Hasil.
String targetGroupOf(ScanItem item) {
  if (item.group.isNotEmpty) return item.group;
  return item.secondaryCode ?? '';
}

/// Urutan tampil daftar Hasil & export (perintah 4 Des 2026): data yang
/// sudah discan di ATAS sesuai urutan scan ([ScanSessionData.scanOrder]),
/// data yang belum discan di BAWAH sesuai urutan file asli. Dipakai
/// BERSAMA oleh tab Hasil dan export supaya urutannya selalu sama.
/// Bila [targetGroup] diisi, hanya item dalam grup target itu.
/// Filter lain (status, pencarian) diterapkan sesudahnya oleh pemanggil
/// tanpa mengubah urutan ini.
List<ScanItem> orderedResultItems(ScanSessionData session, {String? targetGroup}) {
  bool inGroup(ScanItem e) =>
      targetGroup == null || targetGroupOf(e) == targetGroup;
  final scanned = session.scannedInScanOrder.where(inGroup).toList();
  final unscanned =
      session.items.where((e) => !e.scanned && inGroup(e)).toList();
  return [...scanned, ...unscanned];
}

/// Daftar nilai target grup unik, terurut (yang kosong tidak ikut).
List<String> targetGroups(ScanSessionData session) {
  final set = <String>{};
  for (final item in session.items) {
    final g = targetGroupOf(item);
    if (g.isNotEmpty) set.add(g);
  }
  final list = set.toList()..sort();
  return list;
}

/// Item-item dalam satu target grup (null = semua grup).
List<ScanItem> itemsInTargetGroup(ScanSessionData session, String? targetGroup) {
  if (targetGroup == null) return session.items;
  return session.items.where((e) => targetGroupOf(e) == targetGroup).toList();
}

/// Ringkasan progres satu kelompok target.
class GroupSummary {
  const GroupSummary({
    required this.group,
    required this.total,
    required this.scanned,
    required this.totalWeight,
  });

  /// Nama kelompok ('' = tanpa kelompok).
  final String group;
  final int total;
  final int scanned;
  final double totalWeight;

  int get remaining => total - scanned;
  double get progress => total == 0 ? 0 : scanned / total;
  bool get isComplete => total > 0 && scanned == total;
  bool get isStarted => scanned > 0;

  String get statusLabel =>
      isComplete ? 'Selesai' : (isStarted ? 'Berjalan' : 'Belum Dimulai');
}

/// Ringkasan per kelompok target, terurut nama kelompok.
/// Bila semua item tanpa kelompok, tetap ada 1 ringkasan (grup '').
List<GroupSummary> groupSummaries(ScanSessionData session) {
  final map = <String, List<ScanItem>>{};
  for (final item in session.items) {
    map.putIfAbsent(targetGroupOf(item), () => []).add(item);
  }
  final keys = map.keys.toList()..sort();
  return keys.map((g) {
    final items = map[g]!;
    return GroupSummary(
      group: g,
      total: items.length,
      scanned: items.where((e) => e.scanned).length,
      totalWeight: items.fold<double>(
        0,
        (sum, e) => sum + parseWeight(e.row['KG'] ?? e.row['kg'] ?? ''),
      ),
    );
  }).toList();
}

/// Apakah satu kelompok target sudah klop (semua itemnya sudah discan)?
/// Dipakai pemisah kelompok di export & daftar Hasil (perintah 3).
bool isGroupComplete(ScanSessionData session, String group) {
  final items = session.items.where((e) => targetGroupOf(e) == group).toList();
  return items.isNotEmpty && items.every((e) => e.scanned);
}

/// Total KG per kelompok target (untuk baris pemisah ekspor).
Map<String, double> weightPerTargetGroup(ScanSessionData session) {
  final map = <String, double>{};
  for (final item in session.items) {
    final g = targetGroupOf(item);
    final w = parseWeight(item.row['KG'] ?? item.row['kg'] ?? '');
    map[g] = (map[g] ?? 0) + w;
  }
  return map;
}

/// Parse berat: "2.5", "2,5", " 3 " -> double. Gagal -> 0.
double parseWeight(String raw) {
  final cleaned = raw.trim().replaceAll(',', '.').replaceAll(RegExp(r'[^0-9.\-]'), '');
  return double.tryParse(cleaned) ?? 0;
