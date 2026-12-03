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

}

/// Total KG per kelompok (untuk baris pemisah ekspor).
Map<String, double> weightPerGroup(ScanSessionData session) {
  final map = <String, double>{};
  for (final item in session.items) {
    final w = parseWeight(item.row['KG'] ?? item.row['kg'] ?? '');
    map[item.group] = (map[item.group] ?? 0) + w;
  }
  return map;
}

/// Kode sesi 6 karakter acak (huruf+angka).
String generateSessionCode() {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final rnd = Random.secure();
  return List.generate(6, (_) => chars[rnd.nextInt(chars.length)]).join();
}

String sessionToJson(ScanSessionData s) => jsonEncode(s.toJson());

ScanSessionData? sessionFromJson(String raw) {
  try {
    return ScanSessionData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  } catch (_) {
    return null;
  }
}

/// ---------------------------------------------------------------------------
/// Model data REJECT (ANTERAJA & SiCepat — perintah 4)
/// ---------------------------------------------------------------------------

/// Status reject yang sah (perintah 4).
const List<String> rejectStatuses = [
  'sedang diproses',
  'sudah dikembalikan',
  'dikirim ulang',
  'lainnya',
];

/// Normalisasi jenis kurir. Perintah 4 memakai ANTERAJA (bukan SPX —
/// SPX adalah nama di aplikasi web lama); data lama yang tersimpan dengan
/// 'spx' dimigrasikan otomatis ke 'anteraja' saat dibaca, jadi data
/// pengguna tidak hilang.
String normalizeCourierType(String v) {
  final t = v.trim().toLowerCase();
  if (t == 'spx' || t == 'shopee express' || t == 'anteraja') return 'anteraja';
  if (t == 'sicepat' || t == 'si cepat') return 'sicepat';
  return t;
}

/// Label kurir untuk tampilan & export.
String courierLabel(String type) {
  final t = normalizeCourierType(type);
  if (t == 'anteraja') return 'ANTERAJA';
  if (t == 'sicepat') return 'SICEPAT';
  return t.toUpperCase();
}

class RejectTrip {
  RejectTrip({
    required this.id,
    required this.courierType, // 'anteraja' atau 'sicepat'
    required this.date, // yyyy-MM-dd
    this.slot,
    required this.title,
  });

  final String id;
  final String courierType;
  final String date;
  final int? slot; // 1-8, hanya ANTERAJA
  final String title;

  Map<String, dynamic> toJson() => {
        'id': id,
        'courierType': courierType,
        'date': date,
        'slot': slot,
        'title': title,
      };

  factory RejectTrip.fromJson(Map<String, dynamic> j) => RejectTrip(
        id: (j['id'] ?? '').toString(),
        courierType: normalizeCourierType((j['courierType'] ?? 'anteraja').toString()),
        date: (j['date'] ?? '').toString(),
        slot: (j['slot'] as num?)?.toInt(),
        title: (j['title'] ?? '').toString(),
      );
}

class RejectSmu {
  RejectSmu({
    required this.id,
    required this.tripId,
    required this.destination,
    required this.smuNumber,
  });

  final String id;
  final String tripId;
  final String destination;
  final String smuNumber;

  Map<String, dynamic> toJson() => {
        'id': id,
        'tripId': tripId,
        'destination': destination,
        'smuNumber': smuNumber,
      };

  factory RejectSmu.fromJson(Map<String, dynamic> j) => RejectSmu(
        id: (j['id'] ?? '').toString(),
        tripId: (j['tripId'] ?? '').toString(),
        destination: (j['destination'] ?? '').toString(),
        smuNumber: (j['smuNumber'] ?? '').toString(),
      );
}

class RejectTo {
  RejectTo({required this.id, required this.smuId, required this.toNumber});

  final String id;
  final String smuId;
  final String toNumber;

  Map<String, dynamic> toJson() => {'id': id, 'smuId': smuId, 'toNumber': toNumber};

  factory RejectTo.fromJson(Map<String, dynamic> j) => RejectTo(
        id: (j['id'] ?? '').toString(),
        smuId: (j['smuId'] ?? '').toString(),
        toNumber: (j['toNumber'] ?? '').toString(),
      );
}

class RejectPackage {
  RejectPackage({
    required this.id,
    this.toId,
    required this.tripId,
    required this.destination,
    required this.resiNumber,
    required this.pcs,
    required this.description,
    this.reason = '',
    this.status = 'sedang diproses',
    this.officer = '',
    this.note = '',
    this.createdDate = '',
  });

  final String id;
  final String? toId; // null untuk SiCepat (tanpa hierarki TO)
  final String tripId;
  final String destination;
  final String resiNumber;
  final int pcs;

  /// Keterangan lama (sebelum v1.0.4 dipakai sebagai alasan).
  /// Disimpan terus untuk kompatibilitas; saat membuat/mengedit resi,
  /// description selalu disamakan dengan [reason].
  final String description;

  /// Alasan reject (teks bebas, perintah 4).
  final String reason;

  /// Status reject: 'sedang diproses' / 'sudah dikembalikan' /
  /// 'dikirim ulang' / 'lainnya'.
  final String status;

  /// Nama petugas yang menangani reject.
  final String officer;

  /// Catatan tambahan.
  final String note;

  /// Tanggal resi dibuat (yyyy-MM-dd).
  final String createdDate;

  /// Alasan yang ditampilkan: field baru, jatuh ke description lama.
  String get reasonOrDescription => reason.isNotEmpty ? reason : description;

  Map<String, dynamic> toJson() => {
        'id': id,
        'toId': toId,
        'tripId': tripId,
        'destination': destination,
        'resiNumber': resiNumber,
        'pcs': pcs,
        'description': description,
        'reason': reason,
        'status': status,
        'officer': officer,
        'note': note,
        'createdDate': createdDate,
      };

  factory RejectPackage.fromJson(Map<String, dynamic> j) => RejectPackage(
        id: (j['id'] ?? '').toString(),
        toId: j['toId']?.toString(),
        tripId: (j['tripId'] ?? '').toString(),
        destination: (j['destination'] ?? '').toString(),
        resiNumber: (j['resiNumber'] ?? '').toString(),
        pcs: (j['pcs'] as num?)?.toInt() ?? 0,
        description: (j['description'] ?? '').toString(),
        reason: (j['reason'] ?? j['description'] ?? '').toString(),
        status: (j['status'] ?? 'sedang diproses').toString(),
        officer: (j['officer'] ?? '').toString(),
        note: (j['note'] ?? '').toString(),
        createdDate: (j['createdDate'] ?? '').toString(),
      );
}

class RejectData {
  RejectData({
    List<RejectTrip>? trips,
    List<RejectSmu>? smus,
    List<RejectTo>? tos,
    List<RejectPackage>? packages,
  })  : trips = trips ?? [],
        smus = smus ?? [],
        tos = tos ?? [],
        packages = packages ?? [];

  final List<RejectTrip> trips;
  final List<RejectSmu> smus;
  final List<RejectTo> tos;
  final List<RejectPackage> packages;

  Map<String, dynamic> toJson() => {
        'trips': trips.map((e) => e.toJson()).toList(),
        'smus': smus.map((e) => e.toJson()).toList(),
        'tos': tos.map((e) => e.toJson()).toList(),
        'packages': packages.map((e) => e.toJson()).toList(),
      };

  factory RejectData.fromJson(Map<String, dynamic> j) => RejectData(
        trips: List<RejectTrip>.from(
          (j['trips'] as List? ?? []).map((e) => RejectTrip.fromJson(e as Map<String, dynamic>)),
        ),
        smus: List<RejectSmu>.from(
          (j['smus'] as List? ?? []).map((e) => RejectSmu.fromJson(e as Map<String, dynamic>)),
        ),
        tos: List<RejectTo>.from(
          (j['tos'] as List? ?? []).map((e) => RejectTo.fromJson(e as Map<String, dynamic>)),
        ),
        packages: List<RejectPackage>.from(
          (j['packages'] as List? ?? [])
              .map((e) => RejectPackage.fromJson(e as Map<String, dynamic>)),
        ),
      );

  factory RejectData.empty() => RejectData();
}

/// Satu baris export reject (perintah 4): Tanggal, Kurir, No SMU, No TO,
/// No Resi, Alasan, Status, Petugas, Catatan.
class RejectExportRow {
  const RejectExportRow({
    required this.date,
    required this.courier,
    required this.smu,
    required this.to,
    required this.resi,
    required this.reason,
    required this.status,
    required this.officer,
    required this.note,
    this.packageId = '',
  });

  final String date;
  final String courier;
  final String smu;
  final String to;
  final String resi;
  final String reason;
  final String status;
  final String officer;
  final String note;

  /// ID paket asal (untuk edit/hapus dari hasil pencarian; tidak diexport).
  final String packageId;

  List<String> get cells => [date, courier, smu, to, resi, reason, status, officer, note];

  Map<String, dynamic> toJson() => {
        'date': date,
        'courier': courier,
        'smu': smu,
        'to': to,
        'resi': resi,
        'reason': reason,
        'status': status,
        'officer': officer,
        'note': note,
        'packageId': packageId,
      };

  factory RejectExportRow.fromJson(Map<String, dynamic> j) => RejectExportRow(
        date: (j['date'] ?? '').toString(),
        courier: (j['courier'] ?? '').toString(),
        smu: (j['smu'] ?? '').toString(),
        to: (j['to'] ?? '').toString(),
        resi: (j['resi'] ?? '').toString(),
        reason: (j['reason'] ?? '').toString(),
        status: (j['status'] ?? '').toString(),
        officer: (j['officer'] ?? '').toString(),
        note: (j['note'] ?? '').toString(),
        packageId: (j['packageId'] ?? '').toString(),
      );
}

/// Ratakan data reject menjadi baris export, dengan filter opsional
/// (kurir, status, pencarian resi/TO/SMU/tanggal/kurir). Urutan: trip
/// terbaru dulu, lalu urutan input resi.
List<RejectExportRow> rejectExportRows(
  RejectData data, {
  String? courier,
  String? status,
  String? query,
}) {
  final trips = data.trips.toList()..sort((a, b) => b.date.compareTo(a.date));
  final q = (query ?? '').trim().toLowerCase();
  final rows = <RejectExportRow>[];
  for (final trip in trips) {
    if (courier != null && trip.courierType != courier) continue;
    final smus = data.smus.where((s) => s.tripId == trip.id).toList();
    final smuById = {for (final s in smus) s.id: s};
    final tos = data.tos.where((t) => smuById.containsKey(t.smuId)).toList();
    final toById = {for (final t in tos) t.id: t};
    for (final p in data.packages.where((p) => p.tripId == trip.id)) {
      if (status != null && p.status != status) continue;
      final to = p.toId == null ? null : toById[p.toId];
      final smu = to == null ? null : smuById[to.smuId];
      final row = RejectExportRow(
        date: trip.date,
        courier: courierLabel(trip.courierType),
        smu: smu?.smuNumber ?? '',
        to: to?.toNumber ?? '',
        resi: p.resiNumber,
        reason: p.reasonOrDescription,
        status: p.status,
        officer: p.officer,
        note: p.note,
        packageId: p.id,
      );
      if (q.isNotEmpty) {
        final hay = [row.date, row.courier, row.smu, row.to, row.resi]
            .join(' ')
            .toLowerCase();
        if (!hay.contains(q)) continue;
      }
      rows.add(row);
    }
  }
  return rows;
}

/// Jumlah resi reject per kurir (untuk ringkasan).
Map<String, int> rejectCountByCourier(RejectData data) {
  final tripCourier = {for (final t in data.trips) t.id: t.courierType};
  final map = <String, int>{'anteraja': 0, 'sicepat': 0};
  for (final p in data.packages) {
    final c = tripCourier[p.tripId];
    if (c == null) continue;
    map[c] = (map[c] ?? 0) + 1;
  }
  return map;
}

/// Jumlah resi reject per status (untuk ringkasan).
Map<String, int> rejectCountByStatus(RejectData data) {
  final map = <String, int>{for (final s in rejectStatuses) s: 0};
  for (final p in data.packages) {
    map[p.status] = (map[p.status] ?? 0) + 1;
  }
  return map;
}

/// Apakah nomor resi sudah ada (duplikat)? Dicari di TO yang sama bila
/// [toId] diisi, di trip yang sama bila [tripId] diisi, atau di seluruh
/// data bila keduanya null. Perintah 4: duplikat ditolak, jangan simpan
/// dua kali.
bool rejectResiExists(
  RejectData data, {
  String? toId,
  String? tripId,
  required String resi,
}) {
  final r = resi.trim();
  if (r.isEmpty) return false;
  return data.packages.any((p) {
    if (p.resiNumber.trim() != r) return false;
    if (toId != null) return p.toId == toId;
    if (tripId != null) return p.tripId == tripId;
    return true;
  });
}

/// Satu catatan riwayat export reject SiCepat (perintah 5/6): tanggal
/// export, nama file, dan snapshot baris yang diexport supaya riwayat
/// bisa dibuka kembali persis seperti saat diexport.
class SicepatExportRecord {
  SicepatExportRecord({
    required this.id,
    required this.exportDate,
    required this.fileName,
    required this.rows,
  });

  /// ID unik catatan.
  final String id;

  /// Waktu export (ISO 8601).
  final String exportDate;

  /// Nama file yang disimpan saat export.
  final String fileName;

  /// Snapshot baris yang diexport.
  final List<RejectExportRow> rows;

  int get rowCount => rows.length;

  Map<String, dynamic> toJson() => {
        'id': id,
        'exportDate': exportDate,
        'fileName': fileName,
        'rows': rows.map((e) => e.toJson()).toList(),
      };

  factory SicepatExportRecord.fromJson(Map<String, dynamic> j) =>
      SicepatExportRecord(
        id: (j['id'] ?? '').toString(),
        exportDate: (j['exportDate'] ?? '').toString(),
        fileName: (j['fileName'] ?? '').toString(),
        rows: List<RejectExportRow>.from(
          (j['rows'] as List? ?? []).map(
            (e) => RejectExportRow.fromJson(e as Map<String, dynamic>),
          ),
        ),
      );
}

String newId() =>
    '${DateTime.now().millisecondsSinceEpoch}${Random().nextInt(9999).toString().padLeft(4, '0')}';

String todayIso() {
  final n = DateTime.now();
  final m = n.month.toString().padLeft(2, '0');
  final d = n.day.toString().padLeft(2, '0');
  return '${n.year}-$m-$d';
}

String formatDateTime(String? iso) {
  if (iso == null || iso.isEmpty) return '-';
  final dt = DateTime.tryParse(iso);
  if (dt == null) return iso;
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(dt.day)}/${two(dt.month)}/${dt.year} ${two(dt.hour)}:${two(dt.minute)}';
}
