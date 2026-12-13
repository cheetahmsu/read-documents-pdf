import 'package:flutter_test/flutter_test.dart';
import 'package:read_documents_pdf/export/table_builder.dart';

import 'helpers.dart';

void main() {
  group('buildTable', () {
    test('rebuilds a 3-column table from text positions', () {
      final page = pageOf([
        line(100, [('STT', 50, 100), ('Họ', 200, 240), ('và', 248, 280), ('tên', 288, 330), ('Số', 600, 640), ('tiền', 648, 700)]),
        line(140, [('1', 60, 75), ('Nguyễn', 200, 300), ('Văn', 308, 360), ('An', 368, 400), ('1.500.000', 600, 720)]),
        // A slightly misaligned row must still be one row.
        line(182, [('2', 60, 75), ('Trần', 200, 260), ('Thị', 268, 310), ('Bình', 318, 380)]),
        line(184, [('250.000', 610, 710)]),
      ]);
      final t = buildTable(page);
      expect(t, [
        ['STT', 'Họ và tên', 'Số tiền'],
        ['1', 'Nguyễn Văn An', '1.500.000'],
        ['2', 'Trần Thị Bình', '250.000'],
      ]);
    });

    test('plain text becomes one column, one row per line', () {
      final page = pageOf([
        line(100, [('Cộng', 50, 120), ('hoà', 128, 180), ('xã', 188, 220), ('hội', 228, 270)]),
        line(140, [('Độc', 50, 100), ('lập', 108, 150)]),
      ]);
      expect(buildTable(page), [
        ['Cộng hoà xã hội'],
        ['Độc lập'],
      ]);
    });

    test('a wide title goes into the nearest column', () {
      final page = pageOf([
        line(40, [('BẢNG', 50, 150), ('LƯƠNG', 160, 280)]),
        line(100, [('A', 50, 70), ('B', 600, 620)]),
        line(140, [('C', 50, 70), ('D', 600, 620)]),
      ]);
      final t = buildTable(page);
      expect(t.first, ['BẢNG LƯƠNG', '']);
      expect(t.sublist(1), [
        ['A', 'B'],
        ['C', 'D'],
      ]);
    });

    test('empty page', () {
      expect(buildTable(pageOf([line(0, [('x', 0, 10)])])..blocks.clear()), isEmpty);
    });
  });

  group('parseCellNumber', () {
    test('Vietnamese/European style', () {
      expect(parseCellNumber('1.500.000'), 1500000);
      expect(parseCellNumber('1.234,5'), 1234.5);
      expect(parseCellNumber('12,5'), 12.5);
      expect(parseCellNumber('-3.000'), -3000);
    });
    test('English style', () {
      expect(parseCellNumber('1,234,567.25'), 1234567.25);
      expect(parseCellNumber('3.14'), 3.14);
      expect(parseCellNumber('42'), 42);
      expect(parseCellNumber('0.5'), 0.5);
    });
    test('stays text', () {
      expect(parseCellNumber('0912345678'), isNull);
      expect(parseCellNumber('12/05/2026'), isNull);
      expect(parseCellNumber('1.23.4'), isNull);
      expect(parseCellNumber('abc'), isNull);
      expect(parseCellNumber('10.'), isNull);
      expect(parseCellNumber(''), isNull);
    });
  });
}
