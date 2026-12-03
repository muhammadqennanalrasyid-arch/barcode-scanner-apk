import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:barcode_scanner_apk/excel_io.dart';
import 'package:barcode_scanner_apk/models.dart';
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

