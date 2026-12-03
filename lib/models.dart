import 'dart:convert';
import 'dart:math';

/// ---------------------------------------------------------------------------
/// Model data Scan (meniru aplikasi web ScanFlow / ADEK HARIANTO)
/// ---------------------------------------------------------------------------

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
  }) : createdAt = createdAt ?? DateTime.now();

  final String fileName;
  final String primaryKey;
  final String? secondaryKey;
  final List<String> columns;
  final List<ScanItem> items;

  /// Spasi: 0 = mati; N = sisipkan N baris kosong setiap N data valid.
  int spasiInterval;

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
/// Model data REJECT (SPX & SiCepat)
/// ---------------------------------------------------------------------------

class RejectTrip {
  RejectTrip({
    required this.id,
    required this.courierType, // 'spx' atau 'sicepat'
    required this.date, // yyyy-MM-dd
    this.slot,
    required this.title,
  });

  final String id;
  final String courierType;
  final String date;
  final int? slot; // 1-8, hanya SPX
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
        courierType: (j['courierType'] ?? 'spx').toString(),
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
  });

  final String id;
  final String? toId; // null untuk SiCepat (tanpa hierarki TO)
  final String tripId;
  final String destination;
  final String resiNumber;
  final int pcs;
  final String description;

  Map<String, dynamic> toJson() => {
        'id': id,
        'toId': toId,
        'tripId': tripId,
        'destination': destination,
        'resiNumber': resiNumber,
        'pcs': pcs,
        'description': description,
      };

  factory RejectPackage.fromJson(Map<String, dynamic> j) => RejectPackage(
        id: (j['id'] ?? '').toString(),
        toId: j['toId']?.toString(),
        tripId: (j['tripId'] ?? '').toString(),
        destination: (j['destination'] ?? '').toString(),
        resiNumber: (j['resiNumber'] ?? '').toString(),
        pcs: (j['pcs'] as num?)?.toInt() ?? 0,
        description: (j['description'] ?? '').toString(),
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
