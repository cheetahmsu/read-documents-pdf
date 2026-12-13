import 'dart:math' as math;
import 'dart:ui' show Rect;

import '../models/ocr.dart';

/// Một ô chữ: một đoạn liền trên cùng một dòng.
class TextSegment {
  TextSegment(this.text, this.rect);
  final String text;
  final Rect rect;

  @override
  String toString() => 'TextSegment($text, $rect)';
}

/// Tách mỗi dòng OCR thành các đoạn tại những khoảng trống rộng
/// (khoảng trống giữa hai cột của bảng).
List<TextSegment> splitSegments(OcrPage page) {
  final out = <TextSegment>[];
  for (final line in page.lines) {
    final words = [...line.words]..sort((a, b) => a.rect.left.compareTo(b.rect.left));
    if (words.isEmpty) {
      if (line.text.trim().isNotEmpty) out.add(TextSegment(line.text.trim(), line.rect));
      continue;
    }
    final h = math.max(1.0, line.rect.height);
    var current = <OcrWord>[words.first];
    void flush() {
      final text = current.map((w) => w.text).join(' ').trim();
      if (text.isEmpty) return;
      var r = current.first.rect;
      for (final w in current.skip(1)) {
        r = r.expandToInclude(w.rect);
      }
      out.add(TextSegment(text, r));
    }

    for (final w in words.skip(1)) {
      final gap = w.rect.left - current.last.rect.right;
      if (gap > h * 1.2) {
        flush();
        current = [w];
      } else {
        current.add(w);
      }
    }
    flush();
  }
  return out;
}

double _median(List<double> v) {
  if (v.isEmpty) return 0;
  final s = [...v]..sort();
  return s[s.length ~/ 2];
}

/// Dựng lại bảng từ vị trí chữ trên trang.
///
/// Các đoạn có tâm gần cùng độ cao thành một hàng. Cột được lấy từ những hàng
/// có từ hai đoạn trở lên, bằng cách gộp các khoảng ngang chồng lên nhau.
/// Văn bản thường (không có cột) sẽ cho bảng một cột, mỗi dòng một hàng.
List<List<String>> buildTable(OcrPage page) {
  final segs = splitSegments(page);
  if (segs.isEmpty) return [];
  final medH = math.max(1.0, _median([for (final s in segs) s.rect.height]));

  // --- Hàng ---
  segs.sort((a, b) => a.rect.center.dy.compareTo(b.rect.center.dy));
  final rows = <List<TextSegment>>[];
  var rowY = 0.0;
  for (final s in segs) {
    final cy = s.rect.center.dy;
    if (rows.isEmpty || cy - rowY > medH * 0.6) {
      rows.add([s]);
      rowY = cy;
    } else {
      final row = rows.last..add(s);
      rowY = row.map((e) => e.rect.center.dy).reduce((a, b) => a + b) / row.length;
    }
  }
  for (final r in rows) {
    r.sort((a, b) => a.rect.left.compareTo(b.rect.left));
  }

  // --- Cột ---
  final tol = medH * 0.3;
  final intervals = <List<double>>[
    for (final r in rows)
      if (r.length >= 2)
        for (final s in r) [s.rect.left, s.rect.right],
  ]..sort((a, b) => a[0].compareTo(b[0]));
  final columns = <List<double>>[];
  for (final iv in intervals) {
    if (columns.isNotEmpty && iv[0] <= columns.last[1] + tol) {
      columns.last[1] = math.max(columns.last[1], iv[1]);
    } else {
      columns.add([iv[0], iv[1]]);
    }
  }
  if (columns.isEmpty) {
    return [
      for (final r in rows) [r.map((s) => s.text).join(' ')],
    ];
  }

  int columnOf(TextSegment s) {
    final cx = s.rect.center.dx;
    for (var i = 0; i < columns.length; i++) {
      if (cx >= columns[i][0] - tol && cx <= columns[i][1] + tol) return i;
    }
    // Không nằm trong cột nào: chọn cột có mép trái gần nhất.
    var best = 0;
    var bestD = double.infinity;
    for (var i = 0; i < columns.length; i++) {
      final d = (s.rect.left - columns[i][0]).abs();
      if (d < bestD) {
        bestD = d;
        best = i;
      }
    }
    return best;
  }

  final table = <List<String>>[];
  for (final r in rows) {
    final cells = List<String>.filled(columns.length, '');
    for (final s in r) {
      final c = columnOf(s);
      cells[c] = cells[c].isEmpty ? s.text : '${cells[c]} ${s.text}';
    }
    table.add(cells);
  }
  return table;
}

/// Đọc số từ ô chữ, hiểu cả cách viết Việt Nam (1.234.567,5) và
/// cách viết quốc tế (1,234,567.5). Trả về `null` nếu không phải số,
/// hoặc nên giữ dạng chữ (số điện thoại, mã có số 0 ở đầu).
num? parseCellNumber(String raw) {
  var s = raw.trim().replaceAll(' ', '');
  if (s.isEmpty) return null;
  var negative = false;
  if (s.startsWith('-')) {
    negative = true;
    s = s.substring(1);
  }
  if (!RegExp(r'^[0-9][0-9.,]*$').hasMatch(s)) return null;
  if (RegExp(r'[.,]$').hasMatch(s)) return null;
  // Giữ dạng chữ cho số bắt đầu bằng 0 như mã, số điện thoại (trừ 0,5 / 0.5).
  if (s.length > 1 && s.startsWith('0') && !RegExp(r'^0[.,]').hasMatch(s)) {
    return null;
  }

  String normalized;
  final dots = '.'.allMatches(s).length;
  final commas = ','.allMatches(s).length;
  if (dots > 0 && commas > 0) {
    // Dấu xuất hiện sau cùng là dấu thập phân.
    final decimal = s.lastIndexOf('.') > s.lastIndexOf(',') ? '.' : ',';
    final thousands = decimal == '.' ? ',' : '.';
    final parts = s.split(decimal);
    if (parts.length != 2) return null;
    if (!_validGroups(parts[0], thousands)) return null;
    normalized = '${parts[0].replaceAll(thousands, '')}.${parts[1]}';
  } else if (dots + commas == 0) {
    normalized = s;
  } else {
    final sep = dots > 0 ? '.' : ',';
    final count = dots + commas;
    final parts = s.split(sep);
    if (count > 1) {
      if (!_validGroups(s, sep)) return null;
      normalized = s.replaceAll(sep, '');
    } else if (parts[1].length == 3) {
      // 1.500 hoặc 1,500: hiểu là hàng nghìn (cách viết phổ biến trên hoá đơn).
      normalized = s.replaceAll(sep, '');
    } else {
      normalized = '${parts[0]}.${parts[1]}';
    }
  }
  final v = num.tryParse(normalized);
  if (v == null) return null;
  final result = normalized.contains('.') ? v.toDouble() : v.toInt();
  return negative ? -result : result;
}

bool _validGroups(String s, String sep) {
  final groups = s.split(sep);
  if (groups.first.isEmpty || groups.first.length > 3) return false;
  return groups.skip(1).every((g) => g.length == 3);
}
