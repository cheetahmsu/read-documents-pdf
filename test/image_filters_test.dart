import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:read_documents_pdf/models/document.dart';
import 'package:read_documents_pdf/services/image_filters.dart';

/// Fake paper page: background going from 140 (shadow on the left) to 220,
/// with dark "text" bars.
img.Image fakePage({int w = 400, int h = 300}) {
  final im = img.Image(width: w, height: h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final paper = 140 + 80 * x ~/ w;
      final isText = (y % 40 < 6) && (x % 50 < 30);
      final v = isText ? paper ~/ 4 : paper;
      im.setPixelRgb(x, y, v, v, (v * 0.95).round());
    }
  }
  return im;
}

double lum(img.Image im, int x, int y) {
  final p = im.getPixel(x, y);
  return (im.numChannels == 1 ? p.r : p.luminance).toDouble();
}

void main() {
  test('Enhance: removes shadow, paper turns white, text stays dark', () {
    final out = applyFilter(fakePage(), PageFilter.auto);
    // Paper pixels in both the shadow and the light area are near white.
    expect(lum(out, 40, 20), greaterThan(245));
    expect(lum(out, 380, 20), greaterThan(245));
    // Text pixels stay dark.
    expect(lum(out, 10, 2), lessThan(60));
    expect(lum(out, 360, 2), lessThan(60));
  });

  test('B&W: only 0 and 255 remain', () {
    final out = applyFilter(fakePage(), PageFilter.bw);
    final values = <num>{};
    for (final p in out) {
      values.add(p.r);
    }
    expect(values, {0, 255});
    expect(lum(out, 10, 2), 0);
    expect(lum(out, 40, 20), 255);
  });

  test('Gray: one channel', () {
    final out = applyFilter(fakePage(), PageFilter.gray);
    expect(out.numChannels, 1);
    expect(lum(out, 40, 20), greaterThan(245));
  });

  test('renderPage rotates and downsizes large images', () {
    final big = img.Image(width: 4000, height: 1000);
    img.fill(big, color: img.ColorRgb8(200, 200, 200));
    final jpg = img.encodeJpg(big);
    final out = img.decodeJpg(renderPage(jpg, PageFilter.original, 1))!;
    expect(out.width, 750);
    expect(out.height, maxPageSide);
  });

  test('renderPage writes gray JPEG without a colour cast', () {
    final jpg = img.encodeJpg(fakePage());
    for (final f in [PageFilter.gray, PageFilter.bw]) {
      final out = img.decodeJpg(renderPage(jpg, f, 0))!;
      final p = out.getPixel(200, 20);
      expect(p.r, greaterThan(230), reason: f.name);
      expect((p.r - p.g).abs(), lessThan(8), reason: f.name);
      expect((p.r - p.b).abs(), lessThan(8), reason: f.name);
    }
  });

  test('otsuThreshold separates two peaks', () {
    final data = List<int>.generate(1000, (i) => i.isEven ? 30 : 220);
    final t = otsuThreshold(Uint8List.fromList(data));
    expect(t, inInclusiveRange(30, 219));
  });
}
