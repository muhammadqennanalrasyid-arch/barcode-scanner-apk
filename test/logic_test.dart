import 'dart:io';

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
}
