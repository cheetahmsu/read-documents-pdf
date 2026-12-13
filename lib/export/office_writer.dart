import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'table_builder.dart';

/// Escapes text for XML and drops control characters XML does not allow.
String xmlEscape(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    if (r == 0x9 || r == 0xA || r == 0xD || (r >= 0x20 && r <= 0xD7FF) ||
        (r >= 0xE000 && r <= 0xFFFD) || (r >= 0x10000 && r <= 0x10FFFF)) {
      switch (r) {
        case 0x26:
          b.write('&amp;');
        case 0x3C:
          b.write('&lt;');
        case 0x3E:
          b.write('&gt;');
        case 0x22:
          b.write('&quot;');
        default:
          b.writeCharCode(r);
      }
    }
  }
  return b.toString();
}

Uint8List _zip(Map<String, String> files) {
  final archive = Archive();
  for (final e in files.entries) {
    final data = utf8.encode(e.value);
    archive.addFile(ArchiveFile(e.key, data.length, data));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

const _xmlHeader = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n';

// ---------------------------------------------------------------------------
// Word (.docx)
// ---------------------------------------------------------------------------

/// Builds a Word file. Each item of [pages] is the text of one page; every
/// non-empty line becomes a paragraph. Pages are separated by page breaks.
Uint8List buildDocx(List<String> pages, {String title = ''}) {
  final body = StringBuffer();
  for (var i = 0; i < pages.length; i++) {
    final paragraphs = pages[i]
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty);
    for (final p in paragraphs) {
      body.write('<w:p><w:r><w:t xml:space="preserve">${xmlEscape(p)}</w:t></w:r></w:p>');
    }
    if (i < pages.length - 1) {
      body.write('<w:p><w:r><w:br w:type="page"/></w:r></w:p>');
    }
  }
  if (body.isEmpty) body.write('<w:p/>');

  final document = '$_xmlHeader'
      '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:body>$body'
      '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/>'
      '<w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1418" '
      'w:header="709" w:footer="709" w:gutter="0"/></w:sectPr>'
      '</w:body></w:document>';

  final styles = '$_xmlHeader'
      '<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:docDefaults><w:rPrDefault><w:rPr>'
      '<w:rFonts w:ascii="Times New Roman" w:hAnsi="Times New Roman" w:cs="Times New Roman" w:eastAsia="Times New Roman"/>'
      '<w:sz w:val="26"/><w:szCs w:val="26"/><w:lang w:val="en-US"/>'
      '</w:rPr></w:rPrDefault>'
      '<w:pPrDefault><w:pPr><w:spacing w:after="120" w:line="300" w:lineRule="auto"/></w:pPr></w:pPrDefault>'
      '</w:docDefaults>'
      '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/></w:style>'
      '</w:styles>';

  final core = '$_xmlHeader'
      '<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" '
      'xmlns:dc="http://purl.org/dc/elements/1.1/">'
      '<dc:title>${xmlEscape(title)}</dc:title></cp:coreProperties>';

  return _zip({
    '[Content_Types].xml': '$_xmlHeader'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
        '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>'
        '<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>'
        '</Types>',
    '_rels/.rels': '$_xmlHeader'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
        '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>'
        '</Relationships>',
    'word/_rels/document.xml.rels': '$_xmlHeader'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
        '</Relationships>',
    'word/document.xml': document,
    'word/styles.xml': styles,
    'docProps/core.xml': core,
  });
}

// ---------------------------------------------------------------------------
// Excel (.xlsx)
// ---------------------------------------------------------------------------

/// One worksheet.
class Sheet {
  Sheet(this.name, this.rows);
  final String name;
  final List<List<String>> rows;
}

/// Excel column name: 0 → A, 25 → Z, 26 → AA.
String columnName(int index) {
  var n = index + 1;
  final b = StringBuffer();
  while (n > 0) {
    final r = (n - 1) % 26;
    b.write(String.fromCharCode(65 + r));
    n = (n - 1) ~/ 26;
  }
  return b.toString().split('').reversed.join();
}

String _sheetName(String name, Set<String> used) {
  var s = name.replaceAll(RegExp(r'[\\/?*\[\]:]'), ' ').trim();
  if (s.isEmpty) s = 'Page';
  if (s.length > 31) s = s.substring(0, 31);
  var candidate = s;
  var i = 2;
  while (used.contains(candidate.toLowerCase())) {
    final suffix = ' ($i)';
    candidate = '${s.length + suffix.length > 31 ? s.substring(0, 31 - suffix.length) : s}$suffix';
    i++;
  }
  used.add(candidate.toLowerCase());
  return candidate;
}

/// Builds an Excel file. Cells that parse as numbers are written as numbers.
Uint8List buildXlsx(List<Sheet> sheets) {
  if (sheets.isEmpty) sheets = [Sheet('Page 1', const [])];
  final used = <String>{};
  final names = [for (final s in sheets) _sheetName(s.name, used)];

  final files = <String, String>{};
  final overrides = StringBuffer();
  final wbSheets = StringBuffer();
  final wbRels = StringBuffer();

  for (var i = 0; i < sheets.length; i++) {
    final n = i + 1;
    files['xl/worksheets/sheet$n.xml'] = _sheetXml(sheets[i].rows);
    overrides.write('<Override PartName="/xl/worksheets/sheet$n.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>');
    wbSheets.write('<sheet name="${xmlEscape(names[i])}" sheetId="$n" r:id="rId$n"/>');
    wbRels.write('<Relationship Id="rId$n" '
        'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" '
        'Target="worksheets/sheet$n.xml"/>');
  }
  final stylesId = sheets.length + 1;
  wbRels.write('<Relationship Id="rId$stylesId" '
      'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" '
      'Target="styles.xml"/>');

  files['[Content_Types].xml'] = '$_xmlHeader'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
      '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
      '$overrides</Types>';
  files['_rels/.rels'] = '$_xmlHeader'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
      '</Relationships>';
  files['xl/workbook.xml'] = '$_xmlHeader'
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<sheets>$wbSheets</sheets></workbook>';
  files['xl/_rels/workbook.xml.rels'] = '$_xmlHeader'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '$wbRels</Relationships>';
  files['xl/styles.xml'] = '$_xmlHeader'
      '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<fonts count="1"><font><sz val="11"/><name val="Arial"/></font></fonts>'
      '<fills count="2"><fill><patternFill patternType="none"/></fill>'
      '<fill><patternFill patternType="gray125"/></fill></fills>'
      '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
      '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
      '<cellXfs count="2"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
      '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0" applyAlignment="1">'
      '<alignment wrapText="1" vertical="top"/></xf></cellXfs>'
      '</styleSheet>';
  return _zip(files);
}

String _sheetXml(List<List<String>> rows) {
  final widths = <int, int>{};
  final data = StringBuffer();
  for (var r = 0; r < rows.length; r++) {
    final row = rows[r];
    data.write('<row r="${r + 1}">');
    for (var c = 0; c < row.length; c++) {
      final text = row[c].trim();
      if (text.isEmpty) continue;
      final ref = '${columnName(c)}${r + 1}';
      widths[c] = (widths[c] ?? 0) < text.length ? text.length : widths[c]!;
      final number = parseCellNumber(text);
      if (number != null) {
        data.write('<c r="$ref"><v>$number</v></c>');
      } else {
        data.write('<c r="$ref" t="inlineStr" s="1"><is><t xml:space="preserve">'
            '${xmlEscape(text)}</t></is></c>');
      }
    }
    data.write('</row>');
  }
  final cols = StringBuffer();
  if (widths.isNotEmpty) {
    cols.write('<cols>');
    final keys = widths.keys.toList()..sort();
    for (final c in keys) {
      final w = (widths[c]! * 1.1 + 2).clamp(8, 60).toStringAsFixed(1);
      cols.write('<col min="${c + 1}" max="${c + 1}" width="$w" customWidth="1"/>');
    }
    cols.write('</cols>');
  }
  return '$_xmlHeader'
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '$cols<sheetData>$data</sheetData></worksheet>';
}
