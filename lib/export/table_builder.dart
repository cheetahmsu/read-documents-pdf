import 'dart:math' as math;
import 'dart:ui' show Rect;

import '../models/ocr.dart';

/// A text segment: a run of words on one line.
class TextSegment {
  TextSegment(this.text, this.rect);
  final String text;
  final Rect rect;

  @override
  String toString() => 'TextSegment($text, $rect)';
}

/// Splits each OCR line into segments at wide gaps (the gap between two
/// table columns).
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

/// Rebuilds a table from the positions of the text on the page.
///
/// Segments whose centres are at about the same height form a row. Columns
/// come from rows with two or more segments, by merging overlapping x ranges.
/// Plain text (no columns) gives a one-column table, one row per line.
List<List<String>> buildTable(OcrPage page) {
  final segs = splitSegments(page);
  if (segs.isEmpty) return [];
  final medH = math.max(1.0, _median([for (final s in segs) s.rect.height]));

  // --- Rows ---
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

  // --- Columns ---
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
    // Not inside any column: pick the column with the nearest left edge.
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

/// Parses a number from a cell, in both Vietnamese/European style (1.234.567,5)
/// and English style (1,234,567.5). Returns `null` if it is not a number or
/// should stay text (phone numbers, codes with a leading zero).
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
  // Keep numbers starting with 0 as text (codes, phone numbers), except 0,5 / 0.5.
  if (s.length > 1 && s.startsWith('0') && !RegExp(r'^0[.,]').hasMatch(s)) {
    return null;
  }

  String normalized;
  final dots = '.'.allMatches(s).length;
  final commas = ','.allMatches(s).length;
  if (dots > 0 && commas > 0) {
    // The separator that appears last is the decimal separator.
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
      // 1.500 or 1,500: read as thousands (common on receipts).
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
