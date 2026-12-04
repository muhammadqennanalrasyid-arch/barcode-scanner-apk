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
///
/// Fungsi ini juga membersihkan xl/styles.xml (lihat _sanitizeStylesXml):
/// sebagian file (mis. ekspor WPS) mendeklarasikan ulang ID format
/// built-in (< 164) sebagai `<numFmt>` custom — ditolak pustaka excel.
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
      if (file.name == 'xl/styles.xml') {
        final content = file.content as List<int>;
        final text = utf8.decode(content);
        final fixed = _sanitizeStylesXml(text);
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

/// Hapus entri `<numFmt>` yang numFmtId-nya < 164 dari blok `<numFmts>`.
///
/// ID 0–163 adalah format BUILT-IN Excel (0 = General, 14 = m/d/yyyy,
/// 3 = #,##0, dst.) — pustaka excel 4.x menolak bila ID itu dideklarasikan
/// ulang sebagai custom ("custom numFmtId starts at 164 but found a value
/// of 0"). Sebagian pengekspor (mis. WPS) menulis ulang ketiganya di
/// `<numFmts>`, sehingga file yang sah di Excel gagal dibuka di aplikasi.
/// Perbaikan: buang entri built-in itu saja — formatnya tetap dikenali
/// pustaka sebagai built-in — dan perbarui count; bila tidak ada entri
/// tersisa, hapus seluruh blok. Referensi numFmtId di `<xf>` (cellXfs /
/// cellStyleXfs) SENGAJA dibiarkan apa adanya: 0/14/3 sudah valid sebagai
/// built-in, jadi pengenalan tanggal/angka tidak berubah.
String _sanitizeStylesXml(String xml) {
  try {
    final blockMatch =
        RegExp(r'<numFmts\b[^>]*>.*?</numFmts>', dotAll: true).firstMatch(xml);
    if (blockMatch == null) return xml; // tidak ada blok / self-closing
    final block = blockMatch.group(0)!;
    final entryRe = RegExp(r'<numFmt\b[^>]*?(?:/>|>.*?</numFmt>)', dotAll: true);
    final idRe = RegExp('numFmtId\\s*=\\s*["\'](\\d+)["\']');
    var kept = 0;
    final cleaned = block.replaceAllMapped(entryRe, (m) {
      final tag = m.group(0)!;
      final idMatch = idRe.firstMatch(tag);
      final id = idMatch == null ? null : int.tryParse(idMatch.group(1)!);
      if (id != null && id < 164) return ''; // built-in: buang
      kept++;
      return tag; // custom (>= 164) atau tak terbaca: pertahankan
    });
    if (kept == 0) return xml.replaceFirst(block, '');
    final withCount = cleaned.replaceFirstMapped(
      RegExp(r'<numFmts\b[^>]*>'),
      (m) => m.group(0)!.replaceAllMapped(
        RegExp('count\\s*=\\s*["\']\\d+["\']'),
        (_) => 'count="$kept"',
      ),
    );
    return xml.replaceFirst(block, withCount);
  } catch (_) {
    return xml;
  }
}

/// Parse file .xlsx (format modern). File .xls lama (Excel 97-2003)
/// TIDAK didukung pustaka Dart — pengguna diminta konversi ke .xlsx/.csv.
///
/// Jalur utama: pustaka excel (setelah sanitasi zip di atas). Bila pustaka
/// tetap gagal (mis. styles.xml rusak parah), jatuh ke parser manual
/// _parseXlsxManually yang membaca sheet XML + sharedStrings langsung —
/// supaya file pengguna tetap bisa di-upload walau styles-nya rusak.
ParsedTable parseXlsx(Uint8List bytes) {
  final sanitized = _normalizeXlsxTargets(bytes);
  try {
    return _parseXlsxWithLibrary(sanitized);
  } catch (_) {
    return _parseXlsxManually(sanitized);
  }
}

/// Teks mentah `<v>` sel angka dari sheet pertama (ref sel -> teks),
/// untuk mempertahankan penulisan angka persis seperti di file upload
/// (perintah 8: "2.500" tetap "2.500", "2050.28" tetap "2050.28").
/// Pustaka excel hanya mengembalikan double sehingga nol di belakang koma
/// hilang. Sel tanggal (style tanggal) dilewati supaya tetap dibaca
/// sebagai tanggal oleh pustaka, bukan sebagai serial.
Map<String, String> _rawNumericCells(Uint8List bytes) {
  try {
    final archive = ZipDecoder().decodeBytes(bytes);
    final parts = <String, String>{};
    for (final file in archive.files) {
      if (!file.isFile) continue;
      if (file.name.startsWith('xl/') && file.name.endsWith('.xml')) {
        parts[file.name] =
            utf8.decode(file.content as List<int>, allowMalformed: true);
      }
    }
    final dateStyles = _dateStyleIndexes(parts['xl/styles.xml']);
    // Bila styles.xml ada tapi tidak terbaca (mis. rusak parah), sel
    // tanggal tidak bisa dikenali — jangan pakai teks mentah sama sekali,
    // supaya serial tanggal tetap diformat seperti dulu oleh pustaka
    // ('46093', bukan '46093.0') dan bukan dikira angka biasa.
    final stylesXml = parts['xl/styles.xml'];
    if (stylesXml != null && !stylesXml.contains('<cellXfs')) return {};
    final sheetXml = parts[_firstSheetPath(parts)] ??
        parts.entries
            .firstWhere(
              (e) => e.key.startsWith('xl/worksheets/'),
              orElse: () => const MapEntry('', ''),
            )
            .value;
    if (sheetXml.isEmpty) return {};
    final out = <String, String>{};
    for (final cellMatch in RegExp(r'<c\b[^>]*?(?:/>|>.*?</c>)', dotAll: true)
        .allMatches(sheetXml)) {
      final tag = cellMatch.group(0)!;
      final ref = _attr(tag, 'r');
      final type = _attr(tag, 't');
      if (ref == null || (type != null && type != 'n')) continue;
      final styleIdx = int.tryParse(_attr(tag, 's') ?? '');
      if (styleIdx != null && dateStyles.contains(styleIdx)) continue;
      final vMatch = RegExp(r'<v>(.*?)</v>', dotAll: true).firstMatch(tag);
      if (vMatch != null && vMatch.group(1)!.isNotEmpty) {
        out[ref] = vMatch.group(1)!;
      }
    }
    return out;
  } catch (_) {
    return {};
  }
}

/// Ref sel Excel dari indeks baris/kolom 0-based, mis. (0, 4) -> 'E1'.
String _cellRef(int rowIndex, int columnIndex) {
  var col = columnIndex + 1;
  var letters = '';
  while (col > 0) {
    final rem = (col - 1) % 26;
    letters = String.fromCharCode(65 + rem) + letters;
    col = (col - 1) ~/ 26;
  }
  return '$letters${rowIndex + 1}';
}

/// Jalur utama parse .xlsx via pustaka excel 4.x.
ParsedTable _parseXlsxWithLibrary(Uint8List bytes) {
  final excel = Excel.decodeBytes(bytes);
  final sheetName = excel.tables.keys.first;
  final sheet = excel.tables[sheetName];
  if (sheet == null || sheet.rows.isEmpty) {
    throw const FormatException('File Excel kosong atau tidak bisa dibaca.');
  }

  // Teks angka mentah dari sheet XML (perintah 8): bila ada, pakai itu
  // supaya penulisan KG persis seperti di file (digit & titik/koma).
  final rawNums = _rawNumericCells(bytes);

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
      String v;
      final cell = c < cells.length ? cells[c] : null;
      if (cell == null) {
        v = '';
      } else {
        // Sel angka: pakai teks mentah dari XML bila tersedia.
        final raw = rawNums[_cellRef(cell.rowIndex, cell.columnIndex)];
        if (raw != null &&
            (cell.value is DoubleCellValue || cell.value is IntCellValue)) {
          v = raw;
        } else {
          v = cellString(cell.value);
        }
      }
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

/// Parser manual darurat untuk .xlsx: baca langsung sheet XML pertama +
/// sharedStrings dari zip, tanpa menyentuh styles.xml sama sekali.
///
/// Dipakai hanya bila Excel.decodeBytes gagal. Menangani: shared string
/// (t="s"), inline string (t="inlineStr"), string hasil rumus (t="str"),
/// angka, boolean; sel error (t="e") dan sel kosong dibaca ''. Angka yang
/// memakai style tanggal (numFmtId tanggal di cellXfs) diubah dari serial
/// Excel menjadi tanggal ISO (yyyy-MM-dd). Bila styles.xml tidak bisa
/// dibaca, angka tanggal tidak dikenali dan tampil apa adanya sebagai
/// serial — kode scan (kolom kunci) tetap berfungsi.
ParsedTable _parseXlsxManually(Uint8List bytes) {
  final archive = ZipDecoder().decodeBytes(bytes);
  final parts = <String, String>{};
  for (final file in archive.files) {
    if (!file.isFile) continue;
    if (file.name.startsWith('xl/') && file.name.endsWith('.xml')) {
      parts[file.name] =
          utf8.decode(file.content as List<int>, allowMalformed: true);
    }
  }

  // 1) Shared strings: tiap <si> = gabungan semua <t> di dalamnya.
  final shared = <String>[];
  final ssXml = parts['xl/sharedStrings.xml'];
  if (ssXml != null) {
    for (final si
        in RegExp(r'<si>(.*?)</si>', dotAll: true).allMatches(ssXml)) {
      final buf = StringBuffer();
      for (final t in RegExp(r'<t[^>]*>(.*?)</t>', dotAll: true)
          .allMatches(si.group(1)!)) {
        buf.write(_xmlUnescape(t.group(1)!));
      }
      shared.add(buf.toString());
    }
  }

  // 2) Style tanggal: indeks style (atribut s di <c>) -> apakah tanggal.
  final dateStyles = _dateStyleIndexes(parts['xl/styles.xml']);

  // 3) Cari sheet pertama lewat workbook.xml + rels; fallback sheet1.xml.
  final sheetXml = parts[_firstSheetPath(parts)] ??
      parts.entries
          .firstWhere(
            (e) => e.key.startsWith('xl/worksheets/'),
            orElse: () => const MapEntry('', ''),
          )
          .value;
  if (sheetXml.isEmpty) {
    throw const FormatException('Sheet tidak ditemukan di file ini.');
  }

  // 4) Baca baris/sel dari sheet XML.
  final grid = <List<String>>[];
  for (final rowMatch in RegExp(r'<row\b[^>]*>(.*?)</row>', dotAll: true)
      .allMatches(sheetXml)) {
    final cells = <int, String>{};
    var maxCol = -1;
    for (final cellMatch in RegExp(r'<c\b[^>]*?(?:/>|>.*?</c>)', dotAll: true)
        .allMatches(rowMatch.group(1)!)) {
      final tag = cellMatch.group(0)!;
      final col = _columnIndex(_attr(tag, 'r') ?? '');
      if (col < 0) continue;
      cells[col] = _manualCellValue(tag, shared, dateStyles);
      if (col > maxCol) maxCol = col;
    }
    if (cells.isEmpty) continue;
    final row = List<String>.filled(maxCol + 1, '');
    cells.forEach((k, v) => row[k] = v);
    grid.add(row);
  }
  return _tableFromGrid(grid);
}

/// Path sheet pertama: sheet/@r:id -> rels Target (relatif terhadap xl/).
/// Mengembalikan null bila tidak bisa ditentukan (pemanggil pakai fallback).
String? _firstSheetPath(Map<String, String> parts) {
  try {
    final workbookXml = parts['xl/workbook.xml'];
    final relsXml = parts['xl/_rels/workbook.xml.rels'];
    if (workbookXml == null || relsXml == null) return null;
    final sheetMatch = RegExp(
      '<sheet\\b[^>]*?r:id\\s*=\\s*["\']([^"\']+)["\']',
    ).firstMatch(workbookXml);
    if (sheetMatch == null) return null;
    final rid = sheetMatch.group(1)!;
    final targets = <String, String>{};
    for (final rel in RegExp(r'<Relationship\b[^>]*?/>', dotAll: true)
        .allMatches(relsXml)) {
      final tag = rel.group(0)!;
      final id = _attr(tag, 'Id');
      final target = _attr(tag, 'Target');
      if (id != null && target != null) targets[id] = target;
    }
    final target = targets[rid];
    if (target == null) return null;
    if (target.startsWith('/')) return target.substring(1);
    return 'xl/$target';
  } catch (_) {
    return null;
  }
}

/// Indeks style (atribut s) yang formatnya tanggal/waktu, dari styles.xml.
/// Mengembalikan himpunan kosong bila styles.xml tidak ada / tidak terbaca.
Set<int> _dateStyleIndexes(String? stylesXml) {
  if (stylesXml == null) return {};
  try {
    // numFmt custom: id -> formatCode (untuk deteksi format tanggal custom).
    final fmtCodes = <int, String>{};
    for (final m in RegExp(r'<numFmt\b[^>]*?/>', dotAll: true)
        .allMatches(stylesXml)) {
      final tag = m.group(0)!;
      final id = int.tryParse(_attr(tag, 'numFmtId') ?? '');
      final code = _attr(tag, 'formatCode');
      if (id != null && code != null) fmtCodes[id] = code;
    }
    final cellXfs = RegExp(r'<cellXfs\b[^>]*>(.*?)</cellXfs>', dotAll: true)
        .firstMatch(stylesXml);
    if (cellXfs == null) return {};
    final result = <int>{};
    var idx = 0;
    for (final m in RegExp(r'<xf\b[^>]*?(?:/>|>.*?</xf>)', dotAll: true)
        .allMatches(cellXfs.group(1)!)) {
      final id = int.tryParse(_attr(m.group(0)!, 'numFmtId') ?? '');
      if (id != null && _isDateNumFmt(id, fmtCodes)) result.add(idx);
      idx++;
    }
    return result;
  } catch (_) {
    return {};
  }
}

/// Apakah numFmtId ini format tanggal/waktu (built-in Excel atau custom
/// yang formatCode-nya mengandung token tanggal). ID tanggal built-in:
/// 14–22, 27–36, 45–47, 50, 57.
bool _isDateNumFmt(int id, Map<int, String> fmtCodes) {
  const builtinDate = {
    14, 15, 16, 17, 18, 19, 20, 21, 22,
    27, 28, 29, 30, 31, 32, 33, 34, 35, 36,
    45, 46, 47, 50, 57,
  };
  if (builtinDate.contains(id)) return true;
  final code = fmtCodes[id];
  if (code == null) return false;
  final stripped = code
      .replaceAll(RegExp(r'"[^"]*"'), '')
      .replaceAll(RegExp(r'\[[^\]]*\]'), '')
      .toLowerCase();
  return stripped.contains('y') ||
      stripped.contains('m') ||
      stripped.contains('d');
}

/// Nilai satu sel `<c>...</c>` dari sheet XML mentah.
String _manualCellValue(
  String tag,
  List<String> shared,
  Set<int> dateStyles,
) {
  final type = _attr(tag, 't');
  final styleIdx = int.tryParse(_attr(tag, 's') ?? '');
  final vMatch = RegExp(r'<v>(.*?)</v>', dotAll: true).firstMatch(tag);
  final v = vMatch == null ? '' : _xmlUnescape(vMatch.group(1)!);
  switch (type) {
    case 's': // shared string
      final idx = int.tryParse(v);
      if (idx == null || idx < 0 || idx >= shared.length) return '';
      return shared[idx];
    case 'inlineStr':
      final buf = StringBuffer();
      final isMatch =
          RegExp(r'<is>(.*?)</is>', dotAll: true).firstMatch(tag);
      if (isMatch != null) {
        for (final t in RegExp(r'<t[^>]*>(.*?)</t>', dotAll: true)
            .allMatches(isMatch.group(1)!)) {
          buf.write(_xmlUnescape(t.group(1)!));
        }
      }
      return buf.toString();
    case 'str': // string hasil rumus, nilainya di <v>
      return v;
    case 'b':
      return v == '1' || v.toLowerCase() == 'true' ? 'true' : 'false';
    case 'e': // sel error
      return '';
    default: // angka (atau tanpa t) — pakai teks mentah apa adanya
      // (perintah 8: "2.500" tetap "2.500", bukan "2.5").
      if (v.isEmpty) return '';
      if (styleIdx != null && dateStyles.contains(styleIdx)) {
        final serial = double.tryParse(v);
        if (serial != null) return _excelSerialToDate(serial);
      }
      // Angka bulat yang ditulis '46093.0' oleh WPS: tampilkan '46093'
      // seperti pustaka (cellString). Hanya '.0' persis di akhir yang
      // dipotong, jadi '2.500' dan '1.20' tetap utuh.
      if (RegExp(r'^-?\d+\.0$').hasMatch(v)) return v.substring(0, v.length - 2);
      return v;
  }
}

/// Serial tanggal Excel -> 'yyyy-MM-dd' (atau ISO datetime bila ada jam).
/// Serial = hari sejak 1899-12-30. Bug kabisat 1900 Excel diabaikan —
/// tidak relevan untuk tanggal modern.
String _excelSerialToDate(double serial) {
  final base = DateTime.utc(1899, 12, 30);
  final days = serial.floor();
  final fraction = serial - days;
  final date = base.add(Duration(days: days));
  if (fraction <= 0) return _isoDate(date);
  final dt = date.add(Duration(milliseconds: (fraction * 86400000).round()));
  return dt.toIso8601String();
}

String _isoDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Indeks kolom (0-based) dari ref sel, mis. 'A1' -> 0, 'AA12' -> 26.
int _columnIndex(String ref) {
  var col = 0;
  var i = 0;
  while (i < ref.length) {
    final c = ref.codeUnitAt(i);
    if (c >= 65 && c <= 90) {
      col = col * 26 + (c - 64);
    } else if (c >= 97 && c <= 122) {
      col = col * 26 + (c - 96);
    } else {
      break;
    }
    i++;
  }
  return i == 0 ? -1 : col - 1;
}

/// Nilai atribut XML (kutip ganda atau tunggal), atau null bila tak ada.
String? _attr(String tag, String name) {
  final m = RegExp('$name\\s*=\\s*["\']([^"\']*)["\']').firstMatch(tag);
  return m?.group(1);
}

/// Unescape entitas XML (&amp; &lt; &gt; &quot; &apos; &#123; &#x1F;).
String _xmlUnescape(String s) {
  if (!s.contains('&')) return s;
  var out = s
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&amp;', '&');
  out = out.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
    final code = int.tryParse(m.group(1)!);
    return code == null ? m.group(0)! : String.fromCharCode(code);
  });
  out = out.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
    final code = int.tryParse(m.group(1)!, radix: 16);
    return code == null ? m.group(0)! : String.fromCharCode(code);
  });
  return out;
}

/// Bentuk ParsedTable dari grid baris mentah, dengan aturan yang sama
/// seperti jalur pustaka: baris pertama = header (berhenti di kolom kosong
/// pertama), baris kosong dilewati, kolom pendek diisi ''.
ParsedTable _tableFromGrid(List<List<String>> grid) {
  final nonEmpty =
      grid.where((r) => r.any((c) => c.trim().isNotEmpty)).toList();
  if (nonEmpty.isEmpty) {
    throw const FormatException('File Excel kosong atau tidak bisa dibaca.');
  }
  final columns = <String>[];
  for (final name in nonEmpty.first) {
    if (name.isEmpty) break;
    columns.add(name);
  }
  if (columns.isEmpty) {
    throw const FormatException('Baris pertama harus berisi nama kolom.');
  }
  final rows = <Map<String, String>>[];
  for (var i = 1; i < nonEmpty.length; i++) {
    final cells = nonEmpty[i];
    final map = <String, String>{};
    for (var c = 0; c < columns.length; c++) {
      map[columns[c]] = c < cells.length ? cells[c] : '';
    }
    if (map.values.any((v) => v.isNotEmpty)) rows.add(map);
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

/// Baris-baris export hasil scan (dipakai .xlsx dan .csv — layoutnya
/// SAMA, perintah 4 Des 2026):
/// 1. Header: semua kolom asli + kolom "Status" (Sudah Scan / Belum
///    Scan); nilai tiap baris dipakai persis seperti string aslinya
///    dari file upload (perintah 8 — KG tidak diformat ulang, digit &
///    titik dipertahankan).
/// 2. Bagian SUDAH SCAN di ATAS, berurutan sesuai URUTAN SCAN
///    (scanOrder), bukan urutan file. Setiap kelompok N data valid
///    yang sudah discan dipisahkan TEPAT 1 baris kosong yang kolom
///    KG-nya berisi JUMLAH KG kelompok itu (spasi perintah 2, kini
///    1 baris; batas mengikuti yang TERCATAT saat scan — Opsi B
///    perintah 14: mengubah interval tidak mengubah batas lama).
///    Bila belum ada batas yang terbentuk, dihitung dengan interval
///    saat ini dari data yang sudah discan.
/// 3. Pemisah kelompok klop (perintah 3): 1 baris per kelompok yang
///    sudah klop, di akhir bagian sudah-scan, berisi total KG
///    kelompok itu. Bila tidak ada kelompok klop, tidak ada baris ini.
/// 4. Bagian BELUM SCAN di BAWAH, urutan file asli, dipisahkan dari
///    bagian sudah-scan dengan 1 baris kosong. Setelah blok belum-scan
///    ada 1 baris kosong yang kolom KG-nya berisi JUMLAH TOTAL KG
///    semua data belum scan.
/// 5. Kasus tepi: spasi mati (interval 0) -> bagian sudah-scan tanpa
///    baris kosong spasi; tidak ada data belum scan -> tidak ada
///    bagian belum-scan; tidak ada data sudah scan -> header + data
///    belum scan + baris jumlah KG-nya.
List<List<String>> exportResultsRows(ScanSessionData session) {
  final headers = [...session.columns, 'Status'];
  final kgIndex = session.columns.indexWhere((c) => c.toUpperCase() == 'KG');
  final rows = <List<String>>[headers];

  List<String> dataRow(ScanItem item) => [
        ...session.columns.map((c) => item.row[c] ?? ''),
        item.scanned ? 'Sudah Scan' : 'Belum Scan',
      ];

  List<String> blankRow({String kgValue = ''}) {
    final row = List<String>.filled(headers.length, '');
    if (kgIndex >= 0 && kgValue.isNotEmpty) row[kgIndex] = kgValue;
    return row;
  }

  double kgOf(ScanItem item) =>
      parseWeight(item.row['KG'] ?? item.row['kg'] ?? '');

  // --- Bagian sudah scan (urutan scan) + spasi 1 baris kosong ---
  // Urutan SAMA dengan daftar tab Hasil: orderedResultItems.
  final ordered = orderedResultItems(session);
  final scanned = ordered.where((e) => e.scanned).toList();
  final unscanned = ordered.where((e) => !e.scanned).toList();
  final breakByIndex = <int, SpasiBreak>{};
  for (final b in session.spasiBreaks) {
    breakByIndex.putIfAbsent(b.afterIndex, () => b);
  }
  // Belum ada batas yang terbentuk: hitung ulang dari data yang sudah
  // discan dengan interval saat ini.
  final useFallback = breakByIndex.isEmpty && session.spasiInterval > 0;
  var fallbackCount = 0;
  var fallbackKg = 0.0;

  for (final item in scanned) {
    rows.add(dataRow(item));
    final fileIndex = session.items.indexOf(item);
    final br = breakByIndex[fileIndex];
    if (br != null) {
      rows.add(blankRow(kgValue: _fmtKg(br.totalKg)));
    } else if (useFallback) {
      fallbackCount++;
      fallbackKg += kgOf(item);
      if (fallbackCount >= session.spasiInterval) {
        rows.add(blankRow(kgValue: _fmtKg(fallbackKg)));
        fallbackCount = 0;
        fallbackKg = 0;
      }
    }
  }

  // --- Pemisah kelompok klop, di akhir bagian sudah-scan ---
  if (scanned.isNotEmpty) {
    final groupTotals = weightPerTargetGroup(session);
    for (final g in groupSummaries(session)) {
      if (!g.isComplete) continue;
      final row = List<String>.filled(headers.length, '');
      row[0] = '--- Total Kelompok ${g.group} ---';
      if (kgIndex >= 0) {
        row[kgIndex] =
            'Total ${g.group}: ${_fmtKg(groupTotals[g.group] ?? 0)} KG';
      }
      rows.add(row);
    }
  }

  // --- Bagian belum scan (urutan file) + jumlah total KG-nya ---
  if (unscanned.isNotEmpty) {
    if (scanned.isNotEmpty) {
      rows.add(List<String>.filled(headers.length, ''));
    }
    for (final item in unscanned) {
      rows.add(dataRow(item));
    }
    final totalKg =
        unscanned.fold<double>(0, (sum, e) => sum + kgOf(e));
    rows.add(blankRow(kgValue: _fmtKg(totalKg)));
  }

  return rows;
}

/// Ekspor hasil scan ke .xlsx (layout lihat [exportResultsRows]).
/// Hanya 1 sheet: createExcel() menyisakan sheet kosong 'Sheet1',
/// jadi sheet bawaan itu diganti namanya menjadi 'Hasil Scan'
/// (perintah 4 Des 2026: hasil export hanya 1 sheet saja).
Uint8List exportResultsXlsx(ScanSessionData session) {
  final excel = Excel.createExcel();
  excel.rename('Sheet1', 'Hasil Scan');
  final sheet = excel['Hasil Scan'];
  for (final row in exportResultsRows(session)) {
    sheet.appendRow(row.map((v) => TextCellValue(v)).toList());
  }
  final bytes = excel.encode();
  if (bytes == null) throw StateError('Gagal membuat file Excel.');
  return Uint8List.fromList(bytes);
}

/// Header export reject (perintah 4). Bila [includeExportDate], kolom
/// "Tanggal Export" (tanggal hari export, perintah 5) di paling kiri.
List<String> rejectExportHeaders({bool includeExportDate = false}) => [
      if (includeExportDate) 'Tanggal Export',
      'Tanggal',
      'Kurir',
      'No SMU',
      'No TO',
      'No Resi',
      'Alasan',
      'Status',
      'Petugas',
      'Catatan',
    ];

/// Ekspor data reject ke .xlsx (perintah 4). Bila [exportDate] diisi,
/// kolom "Tanggal Export" ditambahkan di paling kiri (perintah 5).
/// Hanya 1 sheet: sheet kosong bawaan 'Sheet1' diganti namanya menjadi
/// 'Reject' (perintah 4 Des 2026: hasil export hanya 1 sheet saja).
Uint8List exportRejectXlsx(
  List<RejectExportRow> rows, {
  String exportDate = '',
}) {
  final excel = Excel.createExcel();
  excel.rename('Sheet1', 'Reject');
  final sheet = excel['Reject'];
  final includeDate = exportDate.isNotEmpty;
  sheet.appendRow(
    rejectExportHeaders(includeExportDate: includeDate)
        .map((h) => TextCellValue(h))
        .toList(),
  );
  for (final row in rows) {
    final cells = [
      if (includeDate) exportDate,
      ...row.cells,
    ];
    sheet.appendRow(cells.map((v) => TextCellValue(v)).toList());
  }
  final bytes = excel.encode();
  if (bytes == null) throw StateError('Gagal membuat file Excel.');
  return Uint8List.fromList(bytes);
}

/// Ekspor data reject ke .csv (perintah 4), kolom sama dengan .xlsx.
String exportRejectCsv(
  List<RejectExportRow> rows, {
  String exportDate = '',
}) {
  final includeDate = exportDate.isNotEmpty;
  final out = <List<String>>[rejectExportHeaders(includeExportDate: includeDate)];
  for (final row in rows) {
    out.add([
      if (includeDate) exportDate,
      ...row.cells,
    ]);
  }
  return const ListToCsvConverter().convert(out);
}

String _fmtKg(double v) {
  if (v == v.truncateToDouble()) return v.toInt().toString();
  return v.toStringAsFixed(2);
}

/// Ekspor hasil scan ke .csv — layout SAMA dengan .xlsx
/// (lihat [exportResultsRows]).
String exportResultsCsv(ScanSessionData session) {
  return const ListToCsvConverter().convert(exportResultsRows(session));
}

/// Nama file ekspor, mis. "hasil-scan-2026-12-03.xlsx".
String exportFileName(String ext) {
  final n = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  return 'hasil-scan-${n.year}-${two(n.month)}-${two(n.day)}.$ext';
}

Uint8List utf8Bytes(String s) => Uint8List.fromList(utf8.encode(s));
