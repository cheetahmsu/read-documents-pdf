import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:read_documents_pdf/models/document.dart';
import 'package:read_documents_pdf/services/document_store.dart';
import 'package:read_documents_pdf/state/app_state.dart';

import 'fakes.dart';

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('scan'));
  tearDown(() => tmp.deleteSync(recursive: true));

  test('scan, save, reload', () async {
    final s = makeState(tmp);
    await s.load();
    expect(s.documents, isEmpty);
    final d = await s.scanNew(ScanSource.camera);
    expect(d, isNotNull);
    expect(d!.pages, hasLength(2));
    for (final p in d.pages) {
      expect(s.store.renderedFile(d, p).existsSync(), isTrue);
      expect(p.filter, PageFilter.auto);
    }
    // The scanner's temporary images were cleaned up.
    expect(Directory('${tmp.path}/scanner').listSync(), isEmpty);

    await s.addPages(d, ScanSource.gallery);
    expect(d.pages, hasLength(4));

    final again = makeState(tmp);
    await again.load();
    expect(again.documents.single.pages.map((p) => p.id), d.pages.map((p) => p.id));
  });

  test('cancelling a scan creates no document', () async {
    final scanner = FakeScanner(Directory('${tmp.path}/scanner')..createSync(recursive: true))..cancel = true;
    final s = makeState(tmp, scanner: scanner);
    await s.load();
    expect(await s.scanNew(ScanSource.camera), isNull);
    expect(s.documents, isEmpty);
  });

  test('rotating swaps the size and clears OCR, changing the filter re-renders', () async {
    final s = makeState(tmp);
    await s.load();
    final d = (await s.scanNew(ScanSource.camera))!;
    final p = d.pages.first;
    await s.recognizePage(d, p);
    expect(p.hasOcr, isTrue);
    final oldFile = s.store.renderedFile(d, p);

    await s.rotate(d, p);
    expect(p.hasOcr, isFalse);
    expect(oldFile.existsSync(), isFalse);
    final rotated = img.decodeJpg(s.store.renderedFile(d, p).readAsBytesSync())!;
    expect(rotated.width, 1100);
    expect(rotated.height, 800);

    await s.setFilter(d, p, PageFilter.bw);
    expect(p.filter, PageFilter.bw);
    expect(s.store.renderedFile(d, p).existsSync(), isTrue);
  });

  test('reorder, delete page, rename, delete document', () async {
    final s = makeState(tmp);
    await s.load();
    final d = (await s.scanNew(ScanSource.camera))!;
    final ids = d.pages.map((p) => p.id).toList();
    await s.reorder(d, 0, 1);
    expect(d.pages.map((p) => p.id), ids.reversed);
    await s.deletePage(d, d.pages.first);
    expect(d.pages.map((p) => p.id), [ids.first]);
    await s.rename(d, '  Hoá đơn tháng 12  ');
    expect(d.name, 'Hoá đơn tháng 12');
    final dir = s.store.dirOf(d);
    await s.deleteDocument(d);
    expect(dir.existsSync(), isFalse);
    expect(s.documents, isEmpty);
  });

  test('recognize, edit text, export all 4 formats', () async {
    final ocr = FakeOcr();
    final s = makeState(tmp, ocr: ocr);
    await s.load();
    final d = (await s.scanNew(ScanSource.camera))!;
    await s.rename(d, 'Hoá đơn: quán/cà phê');
    expect(s.needsOcr(d), isTrue);
    final progress = <(int, int)>[];
    await s.ensureOcr(d, onProgress: (a, b) => progress.add((a, b)));
    expect(progress.last, (2, 2));
    expect(ocr.calls, 2);
    await s.ensureOcr(d);
    expect(ocr.calls, 2, reason: 'does not run again when results exist');

    expect(await s.pageText(d, d.pages.first), 'Mặt hàng Giá Cà phê 25.000');
    await s.setPageText(d, d.pages.first, 'Đã sửa\nDòng hai');
    expect(d.pages.first.editedText, 'Đã sửa\nDòng hai');

    final pdf = await s.export(d, ExportFormat.pdf);
    expect(pdf.path, endsWith('Hoá đơn- quán-cà phê.pdf'));
    expect(String.fromCharCodes(pdf.readAsBytesSync().take(5)), '%PDF-');

    final docx = await s.export(d, ExportFormat.word);
    final docXml = utf8.decode(ZipDecoder()
        .decodeBytes(docx.readAsBytesSync())
        .findFile('word/document.xml')!
        .content);
    expect(docXml, contains('<w:t xml:space="preserve">Dòng hai</w:t>'));
    expect(docXml, contains('Mặt hàng Giá Cà phê 25.000'), reason: 'unedited page 2 uses the OCR text');

    final xlsx = await s.export(d, ExportFormat.excel);
    final sheet = ZipDecoder().decodeBytes(xlsx.readAsBytesSync()).findFile('xl/worksheets/sheet1.xml')!;
    final sheetXml = String.fromCharCodes(sheet.content);
    expect(sheetXml, contains('<v>25000</v>'));

    final txt = await s.export(d, ExportFormat.text);
    final bytes = txt.readAsBytesSync();
    expect(bytes.take(3), [0xEF, 0xBB, 0xBF]);
    expect(utf8.decode(bytes.sublist(3)), 'Đã sửa\nDòng hai\n\nMặt hàng Giá Cà phê 25.000');
  });

  test('safeFileName', () {
    expect(safeFileName('a/b:c*?"<>|'), 'a-b-c------');
    expect(safeFileName('   '), 'Tai-lieu');
    expect(safeFileName('Giấy  khai sinh'), 'Giấy khai sinh');
  });
}
