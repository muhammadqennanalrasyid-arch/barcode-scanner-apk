import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:barcode_scanner_apk/excel_io.dart';
import 'package:barcode_scanner_apk/models.dart';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';

ScanSessionData sampleSession() {
  return buildSession(
    fileName: 'contoh-data.xlsx',
    table: ParsedTable(
      columns: ['TO NUMBER', 'LT Number', 'Nama', 'KG', 'kelompok'],
      rows: [
        {'TO NUMBER': 'TO202609277485A', 'LT Number': 'KOM.240718.0961', 'Nama': 'Budi', 'KG': '2.5', 'kelompok': 'CGK'},
        {'TO NUMBER': 'TO202609277486B', 'LT Number': 'KOM.240718.0962', 'Nama': 'Siti', 'KG': '1,2', 'kelompok': 'BTH'},
        {'TO NUMBER': 'TO202609277487C', 'LT Number': 'KOM.240718.0963', 'Nama': 'Agus', 'KG': '3', 'kelompok': 'CGK'},
      ],
    ),
    primaryKey: 'TO NUMBER',
    secondaryKey: 'LT Number',
  );
}

void main() {
  test('pencocokan exact: kunci utama cocok', () {
    final s = sampleSession();
    final r = matchCode(s, 'TO202609277485A');
    expect(r.matched, isTrue);
    expect(r.item!.row['Nama'], 'Budi');
    expect(r.alreadyScanned, isFalse);
  });

  test('pencocokan case-sensitive & spasi ikut dihitung', () {
    final s = sampleSession();
    expect(matchCode(s, 'to202609277485a').matched, isFalse);
    expect(matchCode(s, 'TO202609277485A ').matched, isFalse);
    expect(matchCode(s, ' TO202609277485A').matched, isFalse);
  });

  test('pencocokan kunci kedua (resi)', () {
    final s = sampleSession();
    final r = matchCode(s, 'KOM.240718.0962');
    expect(r.matched, isTrue);
    expect(r.item!.code, 'TO202609277486B');
  });

  test('kode tidak ada -> TIDAK COCOK', () {
    final s = sampleSession();
    expect(matchCode(s, 'TO999999999999Z').matched, isFalse);
  });

  test('parseWeight menerima titik dan koma desimal', () {
    expect(parseWeight('2.5'), 2.5);
    expect(parseWeight('1,2'), 1.2);
    expect(parseWeight('3'), 3.0);
    expect(parseWeight(''), 0);
    expect(parseWeight('abc'), 0);
  });

  test('total berat & berat per kelompok', () {
    final s = sampleSession();
    expect(s.totalWeight, closeTo(6.7, 0.001));
    final per = weightPerGroup(s);
    expect(per['CGK'], closeTo(5.5, 0.001));
    expect(per['BTH'], closeTo(1.2, 0.001));
  });

  test('duplikat terdeteksi setelah item ditandai discan', () {
    final s = sampleSession();
    final item = s.items.first;
    item.scanned = true;
    final r = matchCode(s, 'TO202609277485A');
    expect(r.matched, isTrue);
    expect(r.alreadyScanned, isTrue);
  });

  test('sesi JSON bolak-balik utuh', () {
    final s = sampleSession();
    s.items.first.scanned = true;
    final restored = sessionFromJson(sessionToJson(s));
    expect(restored, isNotNull);
    expect(restored!.total, 3);
    expect(restored.items.first.scanned, isTrue);
    expect(restored.primaryKey, 'TO NUMBER');
  });

  test('kode sesi 6 karakter', () {
    expect(generateSessionCode().length, 6);
  });

  test('daftar grup target dari file contoh (kolom kelompok)', () {
    final s = sampleSession();
    expect(targetGroups(s), ['BTH', 'CGK']);
    expect(targetGroupOf(s.items[0]), 'CGK');
    expect(itemsInTargetGroup(s, 'CGK').length, 2);
    expect(itemsInTargetGroup(s, null).length, 3);
  });

  test('matchCode dengan targetGroup: kode grup lain TIDAK COCOK', () {
    final s = sampleSession();
    // Kode Budi ada di CGK, bukan BTH.
    expect(matchCode(s, 'TO202609277485A', targetGroup: 'CGK').matched, isTrue);
    expect(matchCode(s, 'TO202609277485A', targetGroup: 'BTH').matched, isFalse);
    // Kunci kedua (resi) juga tunduk pada target yang sama.
    expect(matchCode(s, 'KOM.240718.0962', targetGroup: 'BTH').matched, isTrue);
    expect(matchCode(s, 'KOM.240718.0962', targetGroup: 'CGK').matched, isFalse);
    // "Semua Grup" (null) cocok seperti biasa.
    expect(matchCode(s, 'TO202609277485A').matched, isTrue);
    expect(matchCode(s, 'TO202609277485A', targetGroup: null).matched, isTrue);
  });

  test('ringkasan per kelompok: jumlah, KG, status & progres', () {
    final s = sampleSession();
    final sums = groupSummaries(s);
    expect(sums.map((e) => e.group).toList(), ['BTH', 'CGK']);
    final cgk = sums.firstWhere((e) => e.group == 'CGK');
    expect(cgk.total, 2);
    expect(cgk.totalWeight, closeTo(5.5, 0.001));
    expect(cgk.scanned, 0);
    expect(cgk.progress, 0);
    expect(cgk.statusLabel, 'Belum Dimulai');
    // Satu discan -> Berjalan, progres 0.5.
    s.items[0].scanned = true;
    final cgk2 = groupSummaries(s).firstWhere((e) => e.group == 'CGK');
    expect(cgk2.scanned, 1);
    expect(cgk2.progress, closeTo(0.5, 0.001));
    expect(cgk2.statusLabel, 'Berjalan');
    // Semua discan -> Selesai.
    s.items[2].scanned = true;
    final cgk3 = groupSummaries(s).firstWhere((e) => e.group == 'CGK');
    expect(cgk3.statusLabel, 'Selesai');
    expect(cgk3.progress, 1);
  });

  test('tanpa kolom kelompok & tanpa kunci kedua: 1 ringkasan tanpa kelompok', () {
    final s = buildSession(
      fileName: 'tanpa-kelompok.xlsx',
      table: ParsedTable(
        columns: ['TO NUMBER', 'Nama'],
        rows: [
          {'TO NUMBER': 'TO1', 'Nama': 'A'},
          {'TO NUMBER': 'TO2', 'Nama': 'B'},
        ],
      ),
      primaryKey: 'TO NUMBER',
    );
    expect(targetGroups(s), isEmpty);
    expect(targetGroupOf(s.items.first), '');
    final sums = groupSummaries(s);
    expect(sums.length, 1);
    expect(sums.first.group, '');
    expect(sums.first.total, 2);
    expect(sums.first.statusLabel, 'Belum Dimulai');
  });

  test('grup target & ringkasan dari file asli SLOT_8 pengguna', () async {
    // File asli hanya ada di workspace ini; di mesin lain test dilewati.
    final file = File('../user/files/SLOT_8___3_DES_2026_1_vimh.xlsx');
    if (!await file.exists()) return;
    final table = parseXlsx(await file.readAsBytes());
    final s = buildSession(
      fileName: 'SLOT_8.xlsx',
      table: table,
      primaryKey: 'TO NUMBER',
      secondaryKey: 'LT Number',
    );
    // Tanpa kolom "kelompok": target = nomor LT (kunci kedua).
    expect(targetGroups(s), ['LT0QC31RAMKL1', 'LT1QC31RQCGT1']);
    expect(targetGroupOf(s.items.first), s.items.first.secondaryCode);
    // Kode dari LT lain tidak cocok bila target dipilih.
    expect(matchCode(s, 'TO20261203NY0KH', targetGroup: 'LT1QC31RQCGT1').matched, isTrue);
    expect(matchCode(s, 'TO20261203NY0KH', targetGroup: 'LT0QC31RAMKL1').matched, isFalse);
    final sums = groupSummaries(s);
    expect(sums.map((e) => e.group).toList(), ['LT0QC31RAMKL1', 'LT1QC31RQCGT1']);
    final lt0 = sums.firstWhere((e) => e.group == 'LT0QC31RAMKL1');
    expect(lt0.total, 114);
    expect(lt0.totalWeight, closeTo(2050.28, 0.001)); // sama seperti web
    expect(lt0.statusLabel, 'Belum Dimulai');
    final lt1 = sums.firstWhere((e) => e.group == 'LT1QC31RQCGT1');
    expect(lt1.total, 22);
    expect(lt1.totalWeight, closeTo(58.39, 0.001));
    expect(lt1.statusLabel, 'Belum Dimulai');
  });

  test('ekspor xlsx menghasilkan byte & berisi kolom Status', () {
    final s = sampleSession();
    s.items.first.scanned = true;
    final bytes = exportResultsXlsx(s);
    expect(bytes.isNotEmpty, isTrue);
    final csv = exportResultsCsv(s);
    expect(csv.contains('Status'), isTrue);
    expect(csv.contains('Sudah Scan'), isTrue);
    expect(csv.contains('Belum Scan'), isTrue);
  });

  test('parseCsv mendeteksi pemisah koma dan titik-koma', () {
    final a = parseCsv('TO NUMBER,Nama\nTO1,Budi\nTO2,Siti\n');
    expect(a.columns, ['TO NUMBER', 'Nama']);
    expect(a.rows.length, 2);
    final b = parseCsv('TO NUMBER;Nama\nTO1;Budi\n');
    expect(b.columns, ['TO NUMBER', 'Nama']);
    expect(b.rows.length, 1);
  });

  test('file contoh assets/contoh-data.xlsx bisa diparse & cocok', () async {
    final bytes = await File('assets/contoh-data.xlsx').readAsBytes();
    final table = parseXlsx(bytes);
    expect(table.columns, ['TO NUMBER', 'LT Number', 'Nama', 'Alamat', 'KG', 'kelompok']);
    expect(table.rows.length, 8);
    final session = buildSession(
      fileName: 'contoh-data.xlsx',
      table: table,
      primaryKey: 'TO NUMBER',
      secondaryKey: 'LT Number',
    );
    expect(session.total, 8);
    expect(session.totalWeight, closeTo(20.9, 0.001));
    expect(matchCode(session, 'TO202609277485A').matched, isTrue);
    expect(matchCode(session, 'KOM.240718.0965').item!.row['Nama'], 'Rudi Hartono');
  });

  test('file dengan numFmtId built-in di <numFmts> (seperti file WPS pengguna) bisa diparse', () async {
    // Blok <numFmts> persis seperti file asli SLOT_8 pengguna: ID 0, 14, 3
    // adalah built-in yang dideklarasikan ulang sebagai custom — dulu
    // melempar "custom numFmtId starts at 164 but found a value of 0".
    final original = await File('assets/contoh-data.xlsx').readAsBytes();
    final bad = _mutateXlsx(
      original,
      'xl/styles.xml',
      _stylesOf(original).replaceFirst(
        '<numFmts count="0"/>',
        '<numFmts count="3"><numFmt numFmtId="0" formatCode="General"/><numFmt numFmtId="14" formatCode="m/d/yyyy"/><numFmt numFmtId="3" formatCode="#,##0"/></numFmts>',
      ),
    );
    final table = parseXlsx(bad);
    expect(table.columns, ['TO NUMBER', 'LT Number', 'Nama', 'Alamat', 'KG', 'kelompok']);
    expect(table.rows.length, 8);
    expect(table.rows.first['TO NUMBER'], 'TO202609277485A');
    expect(table.rows.first['KG'], '2.5');
    final session = buildSession(
      fileName: 'uji-numfmt.xlsx',
      table: table,
      primaryKey: 'TO NUMBER',
      secondaryKey: 'LT Number',
    );
    expect(session.totalWeight, closeTo(20.9, 0.001));
    expect(matchCode(session, 'KOM.240718.0965').item!.row['Nama'], 'Rudi Hartono');
  });

  test('numFmt custom >= 164 di <numFmts> tetap dipertahankan', () async {
    final original = await File('assets/contoh-data.xlsx').readAsBytes();
    final mixed = _mutateXlsx(
      original,
      'xl/styles.xml',
      _stylesOf(original).replaceFirst(
        '<numFmts count="0"/>',
        '<numFmts count="2"><numFmt numFmtId="0" formatCode="General"/><numFmt numFmtId="200" formatCode="0.0%"/></numFmts>',
      ),
    );
    final table = parseXlsx(mixed);
    expect(table.rows.length, 8);
    expect(table.rows.first['TO NUMBER'], 'TO202609277485A');
  });

  test('fallback manual: styles.xml rusak parah tetap bisa diparse', () async {
    // styles.xml sampah -> Excel.decodeBytes melempar XmlParserException,
    // parseXlsx harus jatuh ke parser manual dan isinya tetap benar.
    final original = await File('assets/contoh-data.xlsx').readAsBytes();
    final broken = _mutateXlsx(original, 'xl/styles.xml', '<<<bukan xml>>>');
    final table = parseXlsx(broken);
    expect(table.columns, ['TO NUMBER', 'LT Number', 'Nama', 'Alamat', 'KG', 'kelompok']);
    expect(table.rows.length, 8);
    expect(table.rows.first['TO NUMBER'], 'TO202609277485A');
    expect(table.rows.first['Nama'], 'Budi Santoso');
    expect(table.rows.first['KG'], '2.5');
    expect(table.rows[4]['Nama'], 'Rudi Hartono');
  });

  test('file asli SLOT_8 pengguna bisa diparse & isinya benar', () async {
    // File asli yang gagal di HP pengguna (15.209 byte, ekspor WPS).
    // Test ini hanya jalan bila file-nya ada di workspace (../user/files/);
    // di mesin lain (mis. CI) test dilewati tanpa gagal.
    final file = File('../user/files/SLOT_8___3_DES_2026_1_vimh.xlsx');
    if (!await file.exists()) {
      // File asli hanya ada di workspace ini; di mesin lain test dilewati.
      return;
    }
    final bytes = await file.readAsBytes();
    final table = parseXlsx(bytes);
    expect(
      table.columns,
      ['DATE', 'SC ORIGIN', 'DESTINATION', 'ID / DRIVER', 'NOPOL', 'TYPE', 'LT Number', 'TO NUMBER', 'P', 'L', 'T', 'kg', 'PCS', 'TRIP'],
    );
    expect(table.rows.length, 136);
    // Baris data pertama: tanggal serial 46093 -> 2026-03-12 (numFmtId 14
    // tetap dikenali sebagai tanggal setelah sanitasi styles).
    expect(table.rows.first['DATE'], '2026-03-12');
    expect(table.rows.first['SC ORIGIN'], 'Medan Amplas DC');
    expect(table.rows.first['ID / DRIVER'], 'USMAN DEMBELE');
    expect(table.rows.first['LT Number'], 'LT1QC31RQCGT1');
    expect(table.rows.first['TO NUMBER'], 'TO20261203NY0KH');
    final session = buildSession(
      fileName: 'SLOT_8.xlsx',
      table: table,
      primaryKey: 'TO NUMBER',
      secondaryKey: 'LT Number',
    );
    expect(session.total, 136);
    expect(matchCode(session, 'TO20261203NY0KH').matched, isTrue);
    expect(matchCode(session, 'TO20261203NY0KH').item!.row['ID / DRIVER'], 'USMAN DEMBELE');
    expect(matchCode(session, 'LT1QC31RQCGT1').item!.code, 'TO20261203NY0KH');

    // Fallback manual pada file asli: styles.xml dibuat sampah total.
    // Karena styles hancur, tanggal tidak bisa dikenali (serial 46093
    // tampil apa adanya) — tapi kode scan tetap benar.
    final brokenStyles = _mutateXlsx(bytes, 'xl/styles.xml', '<<<bukan xml>>>');
    final t2 = parseXlsx(brokenStyles);
    expect(t2.columns, table.columns);
    expect(t2.rows.length, 136);
    expect(t2.rows.first['TO NUMBER'], 'TO20261203NY0KH');
    expect(t2.rows.first['ID / DRIVER'], 'USMAN DEMBELE');
    expect(t2.rows.first['DATE'], '46093');

    // Fallback manual dengan styles masih utuh: styles dibuat gagal di
    // pustaka lewat numFmtId non-angka — tanggal tetap dikenali.
    final badId = _mutateXlsx(
      bytes,
      'xl/styles.xml',
      _stylesOf(bytes).replaceFirst(
        '<numFmt numFmtId="0" formatCode="General"/>',
        '<numFmt numFmtId="abc" formatCode="General"/>',
      ),
    );
    final t3 = parseXlsx(badId);
    expect(t3.rows.length, 136);
    expect(t3.rows.first['DATE'], '2026-03-12');
    expect(t3.rows.first['TO NUMBER'], 'TO20261203NY0KH');
  });

  // ---------------------------------------------------------------
  // Perintah 2/3/8/14 — spasi, pemisah kelompok, KG persis (v1.0.4)
  // ---------------------------------------------------------------

  test('KG export sama persis dengan upload: "2.500" tetap "2.500" (perintah 8)', () async {
    final original = await File('assets/contoh-data.xlsx').readAsBytes();
    final sheetXml = _sheetOf(original);
    final mutated = _mutateXlsx(
      original,
      'xl/worksheets/sheet1.xml',
      sheetXml.replaceFirst('<v>2.5</v>', '<v>2.500</v>'),
    );
    final table = parseXlsx(mutated);
    expect(table.rows.first['KG'], '2.500');
    final session = buildSession(
      fileName: 'uji-kg.xlsx',
      table: table,
      primaryKey: 'TO NUMBER',
      secondaryKey: 'LT Number',
    );
    final rows = _exportRows(exportResultsXlsx(session));
    expect(rows[1][4], '2.500');
  });

  test('spasi: baris kosong membawa jumlah KG kelompoknya (perintah 2)', () {
    final s = _spasiSession();
    for (var i = 0; i < 4; i++) {
      s.items[i].scanned = true;
      s.registerScanned(i, double.parse(s.items[i].row['KG']!.replaceAll(',', '.')));
    }
    expect(s.spasiBreaks.length, 2);
    expect(s.spasiBreaks[0].totalKg, closeTo(3.7, 0.001));
    expect(s.spasiBreaks[1].totalKg, closeTo(7, 0.001));
    final rows = _exportRows(exportResultsXlsx(s));
    // header, TO1, TO2, kosong(KG 3.70), kosong, TO3, TO4, kosong(KG 7), kosong, pemisah.
    expect(rows[3][0], '');
    expect(rows[3][1], '3.70');
    expect(rows[4][0], '');
    expect(rows[7][0], '');
    expect(rows[7][1], '7');
    expect(rows[8][0], '');
  });

  test('spasi Opsi B: ubah interval setelah scan, batas lama tetap (perintah 14)', () {
    final s = _spasiSession(); // 6 baris, KG 1, kelompok CGK, interval 2.
    for (var i = 0; i < 2; i++) {
      s.items[i].scanned = true;
      s.registerScanned(i, 1);
    }
    expect(s.spasiBreaks.length, 1);
    s.spasiInterval = 3;
    for (var i = 2; i < 5; i++) {
      s.items[i].scanned = true;
      s.registerScanned(i, 1);
    }
    expect(s.spasiBreaks.length, 2);
    expect(s.spasiBreaks[0].size, 2);
    expect(s.spasiBreaks[0].afterIndex, 1);
    expect(s.spasiBreaks[1].size, 3);
    expect(s.spasiBreaks[1].afterIndex, 4);
    final rows = _exportRows(exportResultsXlsx(s));
    // header + 6 data + 2 kosong + 3 kosong (TO6 belum discan -> belum klop).
    expect(rows.length, 12);
    expect(rows[3][0], '');
    expect(rows[3][1], '2');
    expect(rows[4][0], '');
    expect(rows[5][0], 'TO3');
    expect(rows[8][0], '');
    expect(rows[8][1], '3');
    expect(rows[10][0], '');
    expect(rows[11][0], 'TO6');
  });

  test('batas spasi Opsi B tersimpan di JSON sesi', () {
    final s = sampleSession();
    s.spasiInterval = 2;
    s.registerScanned(0, 2.5);
    s.registerScanned(1, 1.2);
    expect(s.spasiBreaks.length, 1);
    final restored = sessionFromJson(sessionToJson(s))!;
    expect(restored.spasiBreaks.length, 1);
    expect(restored.spasiBreaks.first.afterIndex, 1);
    expect(restored.spasiBreaks.first.size, 2);
    expect(restored.spasiBreaks.first.totalKg, closeTo(3.7, 0.001));
  });

  test('pemisah kelompok hanya bila kelompok klop (perintah 3)', () {
    final s = sampleSession(); // CGK, BTH, CGK.
    s.items[0].scanned = true;
    s.items[2].scanned = true;
    final rows = _exportRows(exportResultsXlsx(s));
    final separators =
        rows.where((r) => r[0].startsWith('--- Total Kelompok')).map((r) => r[0]).toList();
    expect(separators, ['--- Total Kelompok CGK ---', '--- Total Kelompok CGK ---']);
    expect(rows.any((r) => r[0].contains('BTH')), isFalse);
  });

  test('isGroupComplete: kelompok klop hanya bila semua discan', () {
    final s = sampleSession();
    expect(isGroupComplete(s, 'CGK'), isFalse);
    s.items[0].scanned = true;
    expect(isGroupComplete(s, 'CGK'), isFalse);
    s.items[2].scanned = true;
    expect(isGroupComplete(s, 'CGK'), isTrue);
    expect(isGroupComplete(s, 'BTH'), isFalse);
    expect(isGroupComplete(s, 'TIDAK-ADA'), isFalse);
  });

  // ---------------------------------------------------------------
  // Perintah 4/5 — Reject ANTERAJA + SiCepat (v1.0.4)
  // ---------------------------------------------------------------

  test('kurir lama "spx" dimigrasikan ke "anteraja" saat dibaca', () {
    final data = RejectData.fromJson({
      'trips': [
        {'id': 't1', 'courierType': 'spx', 'date': '2026-10-01', 'slot': 1, 'title': 'X'}
      ],
      'smus': [],
      'tos': [],
      'packages': [],
    });
    expect(data.trips.first.courierType, 'anteraja');
    expect(courierLabel('spx'), 'ANTERAJA');
    expect(courierLabel('anteraja'), 'ANTERAJA');
    expect(courierLabel('sicepat'), 'SICEPAT');
  });

  test('field baru RejectPackage bolak-balik JSON + alasan jatuh ke description lama', () {
    final p = RejectPackage(
      id: 'p1',
      tripId: 't1',
      destination: 'CGK',
      resiNumber: 'R1',
      pcs: 2,
      description: 'AEROSOL',
      reason: 'AEROSOL',
      status: 'dikirim ulang',
      officer: 'Budi',
      note: 'cek',
      createdDate: '2026-10-01',
    );
    final back = RejectPackage.fromJson(p.toJson());
    expect(back.reason, 'AEROSOL');
    expect(back.status, 'dikirim ulang');
    expect(back.officer, 'Budi');
    expect(back.note, 'cek');
    expect(back.createdDate, '2026-10-01');
    // Data lama tanpa field baru: alasan jatuh ke description, status default.
    final legacy = RejectPackage.fromJson({
      'id': 'p2',
      'tripId': 't1',
      'destination': '',
      'resiNumber': 'R2',
      'pcs': 1,
      'description': 'BATERAI',
    });
    expect(legacy.reason, 'BATERAI');
    expect(legacy.status, 'sedang diproses');
    expect(legacy.officer, '');
  });

  test('export reject: baris, filter kurir/status, pencarian (perintah 4)', () {
    final d = _sampleReject();
    final all = rejectExportRows(d);
    expect(all.length, 3);
    expect(all.first.courier, 'ANTERAJA'); // Trip terbaru dulu.
    expect(all.first.cells, [
      '2026-10-02',
      'ANTERAJA',
      '888-1',
      'TO1',
      'RESI1',
      'AEROSOL',
      'sedang diproses',
      'Budi',
      '',
    ]);
    expect(rejectExportRows(d, courier: 'sicepat').length, 1);
    expect(rejectExportRows(d, status: 'sudah dikembalikan').length, 1);
    expect(rejectExportRows(d, query: '888-1').length, 2); // p1 & p2 satu SMU.
    expect(rejectExportRows(d, query: 'SC123').length, 1);
    expect(rejectExportRows(d, query: '2026-10-01').length, 1);
    expect(rejectCountByCourier(d), {'anteraja': 2, 'sicepat': 1});
    final byStatus = rejectCountByStatus(d);
    expect(byStatus['sedang diproses'], 1);
    expect(byStatus['dikirim ulang'], 1);
  });

  test('export reject xlsx/csv: header & tanggal export SiCepat (perintah 4/5)', () {
    final d = _sampleReject();
    final rows = rejectExportRows(d, courier: 'sicepat');
    final xlsx = exportRejectXlsx(rows, exportDate: '2026-10-03');
    final decoded = _exportRows(xlsx);
    expect(decoded.first, [
      'Tanggal Export',
      'Tanggal',
      'Kurir',
      'No SMU',
      'No TO',
      'No Resi',
      'Alasan',
      'Status',
      'Petugas',
      'Catatan',
    ]);
    expect(decoded[1][0], '2026-10-03');
    expect(decoded[1][5], 'SC123');
    final csv = exportRejectCsv(rows, exportDate: '2026-10-03');
    expect(csv.startsWith('Tanggal Export,Tanggal,Kurir'), isTrue);
    expect(csv.contains('SC123'), isTrue);
    // Tanpa tanggal export: header standar tanpa kolom pertama.
    expect(exportRejectXlsx(rejectExportRows(d)).isNotEmpty, isTrue);
    final plain = _exportRows(exportRejectXlsx(rejectExportRows(d)));
    expect(plain.first.first, 'Tanggal');
  });

  test('duplikat resi reject ditolak di TO/trip yang sama (perintah 4)', () {
    final d = _sampleReject();
    expect(rejectResiExists(d, toId: 'to1', resi: 'RESI1'), isTrue);
    expect(rejectResiExists(d, toId: 'to1', resi: 'RESI9'), isFalse);
    expect(rejectResiExists(d, tripId: 't2', resi: 'SC123'), isTrue);
    expect(rejectResiExists(d, tripId: 't1', resi: 'SC123'), isFalse);
  });

  test('riwayat export SiCepat bolak-balik JSON', () {
    final d = _sampleReject();
    final rec = SicepatExportRecord(
      id: 'h1',
      exportDate: '2026-10-03T10:00:00',
      fileName: 'reject-sicepat-2026-10-03.xlsx',
      rows: rejectExportRows(d, courier: 'sicepat'),
    );
    final back = SicepatExportRecord.fromJson(rec.toJson());
    expect(back.rowCount, 1);
    expect(back.rows.first.resi, 'SC123');
    expect(back.fileName, 'reject-sicepat-2026-10-03.xlsx');
  });
}

ScanSessionData _spasiSession() {
  return buildSession(
    fileName: 'spasi.xlsx',
    table: ParsedTable(
      columns: ['TO NUMBER', 'KG', 'kelompok'],
      rows: [
        {'TO NUMBER': 'TO1', 'KG': '2.5', 'kelompok': 'CGK'},
        {'TO NUMBER': 'TO2', 'KG': '1.2', 'kelompok': 'CGK'},
        {'TO NUMBER': 'TO3', 'KG': '3', 'kelompok': 'CGK'},
        {'TO NUMBER': 'TO4', 'KG': '4', 'kelompok': 'CGK'},
        {'TO NUMBER': 'TO5', 'KG': '1', 'kelompok': 'CGK'},
        {'TO NUMBER': 'TO6', 'KG': '1', 'kelompok': 'CGK'},
      ],
    ),
    primaryKey: 'TO NUMBER',
    spasiInterval: 2,
  );
}

RejectData _sampleReject() {
  final data = RejectData();
  data.trips.addAll([
    RejectTrip(id: 't1', courierType: 'anteraja', date: '2026-10-02', slot: 1, title: 'REJECT 1'),
    RejectTrip(id: 't2', courierType: 'sicepat', date: '2026-10-01', title: 'REJECT SC'),
  ]);
  data.smus.add(RejectSmu(id: 's1', tripId: 't1', destination: 'CGK', smuNumber: '888-1'));
  data.tos.add(RejectTo(id: 'to1', smuId: 's1', toNumber: 'TO1'));
  data.packages.addAll([
    RejectPackage(
      id: 'p1',
      toId: 'to1',
      tripId: 't1',
      destination: 'CGK',
      resiNumber: 'RESI1',
      pcs: 1,
      description: 'AEROSOL',
      reason: 'AEROSOL',
      status: 'sedang diproses',
      officer: 'Budi',
      createdDate: '2026-10-02',
    ),
    RejectPackage(
      id: 'p2',
      toId: 'to1',
      tripId: 't1',
      destination: 'CGK',
      resiNumber: 'RESI2',
      pcs: 2,
      description: '',
      status: 'sudah dikembalikan',
      createdDate: '2026-10-02',
    ),
    RejectPackage(
      id: 'p3',
      tripId: 't2',
      destination: 'BTH',
      resiNumber: 'SC123',
      pcs: 1,
      description: 'RUSAK',
      reason: 'RUSAK',
      status: 'dikirim ulang',
      officer: 'Siti',
      note: 'cepat',
      createdDate: '2026-10-01',
    ),
  ]);
  return data;
}

/// Baris-baris sheet pertama file .xlsx hasil export (string per sel).
/// Pustaka excel menyisakan sheet kosong 'Sheet1' di file hasil export —
/// pilih sheet yang benar-benar berisi baris.
List<List<String>> _exportRows(Uint8List bytes) {
  final excel = Excel.decodeBytes(bytes);
  final sheet = excel.tables.values.firstWhere(
    (s) => s.rows.isNotEmpty,
    orElse: () => excel.tables.values.first,
  );
  return sheet.rows
      .map((r) => r.map((c) => c == null ? '' : cellString(c.value)).toList())
      .toList();
}

/// Isi xl/worksheets/sheet1.xml dari sebuah file .xlsx (sebagai string).
String _sheetOf(Uint8List bytes) {
  final archive = ZipDecoder().decodeBytes(bytes);
  final file = archive.files.firstWhere((f) => f.name == 'xl/worksheets/sheet1.xml');
  return utf8.decode(file.content as List<int>);
}

/// Ganti isi satu entry di dalam zip .xlsx, kembalikan byte file baru.
Uint8List _mutateXlsx(Uint8List original, String name, String newContent) {
  final archive = ZipDecoder().decodeBytes(original);
  final out = Archive();
  for (final file in archive.files) {
    if (!file.isFile) continue;
    if (file.name == name) {
      final fb = utf8.encode(newContent);
      out.addFile(ArchiveFile(file.name, fb.length, fb));
    } else {
      out.addFile(file);
    }
  }
  return Uint8List.fromList(ZipEncoder().encode(out)!);
}

/// Isi xl/styles.xml dari sebuah file .xlsx (sebagai string).
String _stylesOf(Uint8List bytes) {
  final archive = ZipDecoder().decodeBytes(bytes);
  final file = archive.files.firstWhere((f) => f.name == 'xl/styles.xml');
  return utf8.decode(file.content as List<int>);
}
