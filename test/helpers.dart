import 'dart:ui';

import 'package:read_documents_pdf/models/ocr.dart';

/// Builds an OCR line from words (text, left, right) at the same height.
OcrLine line(double top, List<(String, double, double)> words, {double h = 20}) {
  final ws = [for (final w in words) OcrWord(w.$1, Rect.fromLTRB(w.$2, top, w.$3, top + h))];
  var r = ws.first.rect;
  for (final w in ws.skip(1)) {
    r = r.expandToInclude(w.rect);
  }
  return OcrLine(words.map((w) => w.$1).join(' '), r, ws);
}

OcrPage pageOf(List<OcrLine> lines, {int width = 1000, int height = 1400}) {
  var r = lines.first.rect;
  for (final l in lines.skip(1)) {
    r = r.expandToInclude(l.rect);
  }
  return OcrPage(width: width, height: height, blocks: [OcrBlock(r, lines)]);
}
