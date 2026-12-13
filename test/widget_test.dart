import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:read_documents_pdf/main.dart';

import 'fakes.dart';

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('scanui'));
  tearDown(() => tmp.deleteSync(recursive: true));

  testWidgets('màn hình chính trống, quét xong mở tài liệu', (tester) async {
    final state = makeState(tmp);
    await tester.runAsync(state.load);
    await tester.pumpWidget(ScanApp(state: state));
    await tester.pump();
    expect(find.text('Chưa có tài liệu nào'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('Quét'));
      // Chờ máy quét giả và xử lý ảnh trong isolate.
      for (var i = 0; i < 100 && state.documents.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      for (var i = 0; i < 100 && (state.documents.firstOrNull?.pages.length ?? 0) < 2; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(find.text('Thêm trang'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.textContaining('2 trang'), findsOneWidget);
  });
}
