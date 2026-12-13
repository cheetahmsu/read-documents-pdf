// Tạo ảnh chụp màn hình cho App Store / Google Play.
// Chạy: flutter test test/screenshots_test.dart --update-goldens --tags screenshots
@Tags(['screenshots'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:read_documents_pdf/main.dart';
import 'package:read_documents_pdf/models/document.dart';
import 'package:read_documents_pdf/models/ocr.dart';
import 'package:read_documents_pdf/state/app_state.dart';

import 'fakes.dart';

const fixtures = 'test/screenshots/fixtures';

Future<void> _loadFont(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    final bytes = File(f).readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

/// Kết quả OCR dựng từ chữ đã vẽ lên ảnh mẫu.
OcrPage _ocrOf(String name) {
  final items = (jsonDecode(File('$fixtures/$name.json').readAsStringSync()) as List).cast<List>();
  Rect r(List v) => Rect.fromLTRB((v[0] as num).toDouble(), (v[1] as num).toDouble(),
      (v[2] as num).toDouble(), (v[3] as num).toDouble());
  // Gộp các mục cùng độ cao thành một dòng.
  final lines = <OcrLine>[];
  final sorted = [...items]..sort((a, b) => (r(a[1]).top - r(b[1]).top).sign.toInt());
  for (final it in sorted) {
    final rect = r(it[1]);
    final words = [for (final w in it[2] as List) OcrWord(w[0] as String, r(w[1] as List))];
    if (lines.isNotEmpty && (lines.last.rect.center.dy - rect.center.dy).abs() < 12) {
      final last = lines.removeLast();
      final ws = [...last.words, ...words]..sort((a, b) => a.rect.left.compareTo(b.rect.left));
      lines.add(OcrLine(ws.map((w) => w.text).join(' '), last.rect.expandToInclude(rect), ws));
    } else {
      lines.add(OcrLine(it[0] as String, rect, words));
    }
  }
  // Dòng sát nhau thành một đoạn.
  final blocks = <OcrBlock>[];
  for (final l in lines) {
    final prev = blocks.isEmpty ? null : blocks.last;
    if (prev != null &&
        l.rect.top - prev.rect.bottom < l.rect.height * 1.2 &&
        l.rect.height < 50 &&
        !l.text.startsWith('Điều')) {
      blocks[blocks.length - 1] = OcrBlock(prev.rect.expandToInclude(l.rect), [...prev.lines, l]);
    } else {
      blocks.add(OcrBlock(l.rect, [l]));
    }
  }
  return OcrPage(width: 1240, height: 1754, blocks: blocks);
}

Future<AppState> _state(Directory tmp) async {
  final s = makeState(tmp);
  final store = s.store;
  Future<ScanDocument> doc(String name, List<String> pages, DateTime t, {bool ocr = false}) async {
    final d = await store.create(name);
    for (final p in pages) {
      final copy = File('${tmp.path}/$p.jpg');
      File('$fixtures/$p.jpg').copySync(copy.path);
      final page = await store.addPage(d, copy.path);
      if (ocr) await store.saveOcr(d, page, _ocrOf(p));
    }
    d.updated = t;
    await store.save(d);
    return d;
  }

  await doc('Giấy mời họp phụ huynh', ['giay_moi'], DateTime(2026, 12, 8, 7, 45));
  await doc('Hợp đồng thuê nhà', ['hop_dong', 'hop_dong_2'], DateTime(2026, 12, 10, 15, 20), ocr: true);
  await doc('Hoá đơn quán cà phê', ['hoa_don'], DateTime(2026, 12, 12, 9, 5), ocr: true);
  await doc('Bảng lương tháng 11', ['hoa_don', 'giay_moi'], DateTime(2026, 11, 30, 17, 0));
  await s.load();
  return s;
}

void main() {
  setUpAll(() async {
    final dir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    await _loadFont('Roboto', ['$dir/Roboto-Regular.ttf', '$dir/Roboto-Medium.ttf', '$dir/Roboto-Bold.ttf']);
    await _loadFont('MaterialIcons', ['$dir/MaterialIcons-Regular.otf']);
  });

  // iPhone 6,3": 1206 x 2622 px = 402 x 874 điểm x3.
  Future<void> shoot(WidgetTester tester, String name, {Future<void> Function(WidgetTester, AppState)? before}) async {
    tester.view.physicalSize = const Size(1206, 2622);
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 186, bottom: 102);
    tester.view.viewPadding = const FakeViewPadding(top: 186, bottom: 102);
    addTearDown(tester.view.reset);
    debugDisableShadows = false;
    final tmp = Directory.systemTemp.createTempSync('shots');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final s = (await tester.runAsync(() => _state(tmp)))!;
    await tester.pumpWidget(ScanApp(state: s, fontFamily: 'Roboto'));
    await tester.pumpAndSettle();
    if (before != null) await before(tester, s);
    await settleImages(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('screenshots/$name.png'));
    await tester.pumpWidget(const SizedBox());
    debugDisableShadows = true;
  }

  testWidgets('1 danh sách', (t) => shoot(t, '1_danh_sach'));

  testWidgets('2 tài liệu', (t) => shoot(t, '2_tai_lieu', before: (t, s) async {
        await t.tap(find.text('Hợp đồng thuê nhà'));
        await t.pumpAndSettle();
      }));

  testWidgets('3 trang', (t) => shoot(t, '3_trang', before: (t, s) async {
        await t.tap(find.text('Hoá đơn quán cà phê'));
        await t.pumpAndSettle();
        await settleImages(t);
        await t.tap(find.text('1'));
        await t.pumpAndSettle();
      }));

  testWidgets('4 chữ', (t) => shoot(t, '4_chu', before: (t, s) async {
        await t.tap(find.text('Hợp đồng thuê nhà'));
        await t.pumpAndSettle();
        await t.tap(find.byTooltip('Nhận dạng chữ'));
        for (var i = 0; i < 100 && find.byType(TextField).evaluate().isEmpty; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
          await t.pump(const Duration(milliseconds: 50));
        }
        await t.pumpAndSettle();
      }));

  testWidgets('5 xuất', (t) => shoot(t, '5_xuat', before: (t, s) async {
        await t.tap(find.text('Hoá đơn quán cà phê'));
        await t.pumpAndSettle();
        await t.tap(find.byTooltip('Xuất và chia sẻ'));
        await t.pumpAndSettle();
      }));
}

/// Đợi ảnh từ file được giải mã thật (cần thời gian thực, không phải giả lập).
Future<void> settleImages(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 20));
  }
}
