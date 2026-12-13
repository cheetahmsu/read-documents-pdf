import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:read_documents_pdf/export/office_writer.dart';
import 'package:xml/xml.dart';

Map<String, String> unzip(List<int> bytes) {
  final a = ZipDecoder().decodeBytes(bytes);
  return {for (final f in a.files) if (f.isFile) f.name: utf8.decode(f.content)};
}

void main() {
  test('columnName', () {
    expect(columnName(0), 'A');
    expect(columnName(25), 'Z');
    expect(columnName(26), 'AA');
    expect(columnName(27), 'AB');
    expect(columnName(701), 'ZZ');
    expect(columnName(702), 'AAA');
  });

  test('xmlEscape drops control characters and escapes special ones', () {
    expect(xmlEscape('a<b>&"c"\u0001'), 'a&lt;b&gt;&amp;&quot;c&quot;');
    expect(xmlEscape('Tiếng Việt'), 'Tiếng Việt');
  });

  test('docx is valid, with page breaks between pages', () {
    final files = unzip(buildDocx(['Đoạn một\n\nĐoạn <hai>', 'Trang hai'], title: 'Hợp đồng'));
    expect(files.keys, containsAll(['[Content_Types].xml', '_rels/.rels', 'word/document.xml', 'word/styles.xml']));
    for (final xml in files.values) {
      XmlDocument.parse(xml);
    }
    final doc = XmlDocument.parse(files['word/document.xml']!);
    final texts = doc.findAllElements('w:t').map((e) => e.innerText).toList();
    expect(texts, ['Đoạn một', 'Đoạn <hai>', 'Trang hai']);
    expect(doc.findAllElements('w:br').single.getAttribute('w:type'), 'page');
  });

  test('xlsx is valid, numbers become number cells, text stays text', () {
    final files = unzip(buildXlsx([
      Sheet('Trang 1', [
        ['Tên', 'Số tiền'],
        ['Bánh mì', '15.000'],
        ['', '0912345678'],
      ]),
      Sheet('Trang 1', [['x']]),
    ]));
    for (final xml in files.values) {
      XmlDocument.parse(xml);
    }
    final wb = XmlDocument.parse(files['xl/workbook.xml']!);
    expect(wb.findAllElements('sheet').map((e) => e.getAttribute('name')), ['Trang 1', 'Trang 1 (2)']);
    final sheet = XmlDocument.parse(files['xl/worksheets/sheet1.xml']!);
    final cells = {for (final c in sheet.findAllElements('c')) c.getAttribute('r'): c};
    expect(cells['A1']!.innerText, 'Tên');
    expect(cells['B2']!.getAttribute('t'), isNull);
    expect(cells['B2']!.innerText, '15000');
    expect(cells.containsKey('A3'), isFalse);
    expect(cells['B3']!.getAttribute('t'), 'inlineStr');
    expect(cells['B3']!.innerText, '0912345678');
  });
}
