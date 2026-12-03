import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:csv/csv.dart';
import 'package:excel/excel.dart';

import 'models.dart';

/// Hasil parsing file upload.
class ParsedTable {
  ParsedTable({required this.columns, required this.rows});

  /// Nama kolom (baris pertama file).
  final List<String> columns;

  /// Baris data: nama kolom -> nilai string.
  final List<Map<String, String>> rows;
}

/// Ubah nilai sel apa pun menjadi string bersih.
/// Pustaka excel 4.x: Data.value adalah CellValue (sealed) — tiap subtipe
/// ditangani eksplisit. TextCellValue.value adalah TextSpan (.text).
String cellString(Object? value) {
  if (value == null) return '';
  if (value is TextCellValue) return value.value.text ?? '';
  if (value is IntCellValue) return value.value.toString();
  if (value is DoubleCellValue) {
    final v = value.value;
    return v == v.truncateToDouble() ? v.toInt().toString() : v.toString();
  }
  if (value is BoolCellValue) return value.value.toString();
  if (value is DateCellValue) {
    return value.asDateTimeUtc().toIso8601String().substring(0, 10);
  }
  if (value is DateTimeCellValue) {
    return value.asDateTimeUtc().toIso8601String();
  }
  if (value is TimeCellValue) return value.toString();
  if (value is FormulaCellValue) return value.formula;
  if (value is double) {
    return value == value.truncateToDouble() ? value.toInt().toString() : value.toString();
  }
  return value.toString().trim();
}

/// Normalisasi Target absolut di xl/_rels/workbook.xml.rels.
///
/// BUG pustaka excel 4.0.6: parser mencari file dengan 'xl/' + Target.
/// File dari openpyxl (dan sebagian tool lain) menulis Target absolut,
/// mis. Target="/xl/worksheets/sheet1.xml" — sehingga parser mencari
/// 'xl//xl/worksheets/sheet1.xml', tidak ketemu, lalu crash (null check).
/// File dari MS Excel biasanya menulis Target relatif sehingga lolos.
/// Perbaikan: ubah semua Target "/xl/..." / "xl/..." menjadi relatif
/// ("worksheets/sheet1.xml", "styles.xml", ...) sebelum decode.
Uint8List _normalizeXlsxTargets(Uint8List bytes) {
  try {
    final archive = ZipDecoder().decodeBytes(bytes);
    var changed = false;
    final out = Archive();
    for (final file in archive.files) {
      if (!file.isFile) continue;
      if (file.name == 'xl/_rels/workbook.xml.rels') {
        final content = file.content as List<int>;
        final text = utf8.decode(content);
        final fixed = text
            .replaceAll('Target="/xl/', 'Target="')
            .replaceAll("Target='/xl/", "Target='")
            .replaceAll('Target="xl/', 'Target="')
            .replaceAll("Target='xl/", "Target='");
        if (fixed != text) {
          changed = true;
          final fb = utf8.encode(fixed);
          out.addFile(ArchiveFile(file.name, fb.length, fb));
          continue;
        }
      }
      out.addFile(file);
    }
    if (!changed) return bytes;
    final encoded = ZipEncoder().encode(out);
    return encoded == null ? bytes : Uint8List.fromList(encoded);
  } catch (_) {
    return bytes; // bila normalisasi gagal, coba parse apa adanya
  }
}

/// Parse file .xlsx (format modern). File .xls lama (Excel 97-2003)
/// TIDAK didukung pustaka Dart — pengguna diminta konversi ke .xlsx/.csv.
ParsedTable parseXlsx(Uint8List bytes) {
  final excel = Excel.decodeBytes(_normalizeXlsxTargets(bytes));
  final sheetName = excel.tables.keys.first;
  final sheet = excel.tables[sheetName];
  if (sheet == null || sheet.rows.isEmpty) {
    throw const FormatException('File Excel kosong atau tidak bisa dibaca.');
  }

  final headerRow = sheet.rows.first;
  final columns = <String>[];
  for (final cell in headerRow) {
    final name = cell == null ? '' : cellString(cell.value);
    if (name.isEmpty) break; // kolom kosong = akhir header
    columns.add(name);
  }
  if (columns.isEmpty) {
    throw const FormatException('Baris pertama harus berisi nama kolom.');
  }

  final rows = <Map<String, String>>[];
  for (var i = 1; i < sheet.rows.length; i++) {
    final cells = sheet.rows[i];
    final map = <String, String>{};
    var anyValue = false;
    for (var c = 0; c < columns.length; c++) {
      final v = c < cells.length && cells[c] != null ? cellString(cells[c]!.value) : '';
      if (v.isNotEmpty) anyValue = true;
      map[columns[c]] = v;
    }
    if (anyValue) rows.add(map); // lewati baris kosong
  }
  if (rows.isEmpty) {
    throw const FormatException('Tidak ada baris data di file ini.');
  }
  return ParsedTable(columns: columns, rows: rows);
}

/// Parse file .csv (pemisah koma atau titik-koma, otomatis dideteksi).
ParsedTable parseCsv(String text) {
  final clean = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final firstLine = clean.split('\n').firstWhere((l) => l.trim().isNotEmpty, orElse: () => '');
  final delimiter = firstLine.split(';').length > firstLine.split(',').length ? ';' : ',';
  final converter = CsvToListConverter(fieldDelimiter: delimiter, eol: '\n');
  final parsed = converter.convert(clean);
  final nonEmpty = parsed.where((r) => r.any((c) => c.toString().trim().isNotEmpty)).toList();
  if (nonEmpty.isEmpty) {
    throw const FormatException('File CSV kosong.');
  }
  final columns = nonEmpty.first.map((c) => c.toString().trim()).where((c) => c.isNotEmpty).toList();
  if (columns.isEmpty) {
    throw const FormatException('Baris pertama harus berisi nama kolom.');
  }
  final rows = <Map<String, String>>[];
  for (var i = 1; i < nonEmpty.length; i++) {
    final cells = nonEmpty[i];
    final map = <String, String>{};
    for (var c = 0; c < columns.length; c++) {
      map[columns[c]] = c < cells.length ? cells[c].toString().trim() : '';
    }
    if (map.values.any((v) => v.isNotEmpty)) rows.add(map);
  }
  if (rows.isEmpty) {
    throw const FormatException('Tidak ada baris data di file ini.');
  }
  return ParsedTable(columns: columns, rows: rows);
}

/// Bentuk sesi scan dari tabel hasil parse + kolom kunci pilihan user.
ScanSessionData buildSession({
  required String fileName,
  required ParsedTable table,
  required String primaryKey,
  String? secondaryKey,
  int spasiInterval = 0,
}) {
  final items = table.rows.map((row) {
    final code = row[primaryKey] ?? '';
    final secondary = secondaryKey == null ? null : row[secondaryKey];
    final group = row['kelompok'] ?? row['Kelompok'] ?? row['KELOMPOK'] ?? '';
    return ScanItem(code: code, secondaryCode: secondary, group: group, row: row);
  }).where((e) => e.code.isNotEmpty).toList();

  if (items.isEmpty) {
    throw const FormatException('Tidak ada baris dengan nilai pada kolom kunci.');
  }
  return ScanSessionData(
    fileName: fileName,
    primaryKey: primaryKey,
    secondaryKey: secondaryKey,
    columns: table.columns,
    items: items,
    spasiInterval: spasiInterval,
    sessionCode: generateSessionCode(),
  );
}

/// Ekspor hasil scan ke .xlsx:
/// - semua kolom asli + kolom "Status" (Sudah Scan / Belum Scan)
/// - baris pemisah antar kelompok berisi total KG kelompok di kolom KG
/// - spasi: setiap N data valid disisipkan N baris kosong (bila aktif)
Uint8List exportResultsXlsx(ScanSessionData session) {
  final excel = Excel.createExcel();
  final sheet = excel['Hasil Scan'];

  final headers = [...session.columns, 'Status'];
  sheet.appendRow(headers.map((h) => TextCellValue(h)).toList());

  final kgIndex = session.columns.indexWhere((c) => c.toUpperCase() == 'KG');
  final groupTotals = weightPerGroup(session);

  var validSinceSpasi = 0;
  String? currentGroup;
  var firstRow = true;

  void appendSeparator(String group) {
    final row = List<String>.filled(headers.length, '');
    if (kgIndex >= 0) {
      final total = groupTotals[group] ?? 0;
      row[kgIndex] = 'Total $group: ${_fmtKg(total)} KG';
    }
    row[0] = '--- Total Kelompok $group ---';
    sheet.appendRow(row.map((v) => TextCellValue(v)).toList());
  }

  for (final item in session.items) {
    if (!firstRow && item.group != currentGroup && currentGroup != null) {
      appendSeparator(currentGroup);
    }
    firstRow = false;
    currentGroup = item.group;

    final values = session.columns.map((c) => item.row[c] ?? '').toList()
      ..add(item.scanned ? 'Sudah Scan' : 'Belum Scan');
    sheet.appendRow(values.map((v) => TextCellValue(v)).toList());

    if (session.spasiInterval > 0) {
      validSinceSpasi++;
      if (validSinceSpasi >= session.spasiInterval) {
        validSinceSpasi = 0;
        for (var i = 0; i < session.spasiInterval; i++) {
          sheet.appendRow(List.filled(headers.length, TextCellValue('')));
        }
      }
    }
  }
  if (currentGroup != null) appendSeparator(currentGroup);

  final bytes = excel.encode();
  if (bytes == null) throw StateError('Gagal membuat file Excel.');
  return Uint8List.fromList(bytes);
}

String _fmtKg(double v) {
  if (v == v.truncateToDouble()) return v.toInt().toString();
  return v.toStringAsFixed(2);
}

/// Ekspor hasil scan ke .csv (cadangan bila Excel gagal).
String exportResultsCsv(ScanSessionData session) {
  final headers = [...session.columns, 'Status'];
  final rows = <List<String>>[headers];
  for (final item in session.items) {
    rows.add([
      ...session.columns.map((c) => item.row[c] ?? ''),
      item.scanned ? 'Sudah Scan' : 'Belum Scan',
    ]);
  }
  return const ListToCsvConverter().convert(rows);
}

/// Nama file ekspor, mis. "hasil-scan-2026-12-03.xlsx".
String exportFileName(String ext) {
  final n = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  return 'hasil-scan-${n.year}-${two(n.month)}-${two(n.day)}.$ext';
}

Uint8List utf8Bytes(String s) => Uint8List.fromList(utf8.encode(s));
