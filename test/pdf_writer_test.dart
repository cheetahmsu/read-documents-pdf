import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:read_documents_pdf/export/pdf_writer.dart';

import 'helpers.dart';

void main() {
  test('PDF has the image and an extractable hidden Vietnamese text layer', () async {
    final im = img.Image(width: 1000, height: 1400);
    img.fill(im, color: img.ColorRgb8(255, 255, 255));
    final jpeg = img.encodeJpg(im);
    final font = File('assets/fonts/NotoSans-Regular.ttf').readAsBytesSync();
    final ocr = pageOf([
      line(100, [('Cộng', 100, 220), ('hoà', 230, 330), ('xã', 340, 390), ('hội', 400, 470)], h: 40),
      line(200, [('Hóa', 100, 200), ('đơn', 210, 300), ('số', 310, 360), ('123', 370, 450)], h: 40),
    ]);
    final bytes = await buildPdf(
      [
        PdfPageInput(jpeg: jpeg, width: 1000, height: 1400, ocr: ocr),
        PdfPageInput(jpeg: jpeg, width: 1000, height: 1400),
      ],
      title: 'Thử',
      fontData: ByteData.sublistView(font),
    );
    expect(String.fromCharCodes(bytes.sublist(0, 5)), '%PDF-');

    final dir = Directory.systemTemp.createTempSync('pdf');
    final f = File('${dir.path}/out.pdf')..writeAsBytesSync(bytes);
    final pdftotext = await Process.run('which', ['pdftotext']);
    if (pdftotext.exitCode != 0) return; // No pdftotext on this machine: skip the text check.
    final r = await Process.run('pdftotext', ['-layout', f.path, '-']);
    final text = r.stdout as String;
    expect(text, contains('Cộng hoà xã hội'));
    expect(text, contains('Hóa đơn số 123'));
    final info = await Process.run('pdfinfo', [f.path]);
    expect(info.stdout as String, matches(RegExp(r'Pages:\s+2')));
  });

  test('A4 puts a landscape image on a landscape page', () async {
    final im = img.Image(width: 1400, height: 1000);
    final bytes = await buildPdf(
      [PdfPageInput(jpeg: img.encodeJpg(im), width: 1400, height: 1000)],
      title: 'A4',
      paper: PdfPaper.a4,
    );
    final dir = Directory.systemTemp.createTempSync('pdf');
    final f = File('${dir.path}/a4.pdf')..writeAsBytesSync(bytes);
    if ((await Process.run('which', ['pdfinfo'])).exitCode != 0) return;
    final info = await Process.run('pdfinfo', [f.path]);
    expect(info.stdout as String, contains('841.89 x 595.28'));
  });
}
