import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:read_documents_pdf/models/ocr.dart';
import 'package:read_documents_pdf/services/document_store.dart';
import 'package:read_documents_pdf/services/ocr_service.dart';
import 'package:read_documents_pdf/state/app_state.dart';

import 'helpers.dart';

class FakeOcr implements OcrEngine {
  int calls = 0;

  @override
  Future<OcrPage> recognize(File image) async {
    calls++;
    final info = img.JpegDecoder().startDecode(await image.readAsBytes())!;
    return pageOf([
      line(100, [('Mặt', 50, 120), ('hàng', 128, 200), ('Giá', 600, 660)]),
      line(140, [('Cà', 50, 90), ('phê', 98, 160), ('25.000', 600, 700)]),
    ], width: info.width, height: info.height);
  }

  @override
  Future<void> dispose() async {}
}

/// Fake scanner: returns [pages] new JPEG images each time.
class FakeScanner {
  FakeScanner(this.dir, {this.pages = 2});
  final Directory dir;
  int pages;
  int _n = 0;
  bool cancel = false;

  Future<List<String>?> call(ScanSource source) async {
    if (cancel) return null;
    return [
      for (var i = 0; i < pages; i++) _write(800, 1100),
    ];
  }

  String _write(int w, int h) {
    final im = img.Image(width: w, height: h);
    img.fill(im, color: img.ColorRgb8(230, 225, 215));
    img.fillRect(im, x1: 50, y1: 100, x2: 300, y2: 120, color: img.ColorRgb8(20, 20, 20));
    final f = File('${dir.path}/scan_${_n++}.jpg')..writeAsBytesSync(img.encodeJpg(im));
    return f.path;
  }
}

AppState makeState(Directory tmp, {FakeScanner? scanner, FakeOcr? ocr}) {
  final scanDir = Directory('${tmp.path}/scanner')..createSync(recursive: true);
  return AppState(
    store: DocumentStore(Directory('${tmp.path}/support/documents')),
    ocr: ocr ?? FakeOcr(),
    scan: (scanner ?? FakeScanner(scanDir)).call,
    loadFont: () async =>
        ByteData.sublistView(File('assets/fonts/NotoSans-Regular.ttf').readAsBytesSync()),
  );
}
