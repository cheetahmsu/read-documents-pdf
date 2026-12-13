import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:read_documents_pdf/models/document.dart';
import 'package:read_documents_pdf/services/image_filters.dart';

/// Trang giấy giả: nền sáng dần từ 140 (bóng tối bên trái) tới 220,
/// có các vạch "chữ" tối.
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
  test('Làm rõ: xoá bóng, giấy thành trắng, chữ vẫn tối', () {
    final out = applyFilter(fakePage(), PageFilter.auto);
    // Điểm giấy ở vùng tối và vùng sáng đều gần trắng.
    expect(lum(out, 40, 20), greaterThan(245));
    expect(lum(out, 380, 20), greaterThan(245));
    // Điểm chữ vẫn tối.
    expect(lum(out, 10, 2), lessThan(60));
    expect(lum(out, 360, 2), lessThan(60));
  });

  test('Đen trắng: chỉ còn 0 và 255', () {
    final out = applyFilter(fakePage(), PageFilter.bw);
    final values = <num>{};
    for (final p in out) {
      values.add(p.r);
    }
    expect(values, {0, 255});
    expect(lum(out, 10, 2), 0);
    expect(lum(out, 40, 20), 255);
  });

  test('Xám: một kênh màu', () {
    final out = applyFilter(fakePage(), PageFilter.gray);
    expect(out.numChannels, 1);
    expect(lum(out, 40, 20), greaterThan(245));
  });

  test('renderPage xoay và thu nhỏ ảnh lớn', () {
    final big = img.Image(width: 4000, height: 1000);
    img.fill(big, color: img.ColorRgb8(200, 200, 200));
    final jpg = img.encodeJpg(big);
    final out = img.decodeJpg(renderPage(jpg, PageFilter.original, 1))!;
    expect(out.width, 750);
    expect(out.height, maxPageSide);
  });

  test('renderPage ảnh đen trắng ra JPEG xám, không bị lệch màu', () {
    final jpg = img.encodeJpg(fakePage());
    for (final f in [PageFilter.gray, PageFilter.bw]) {
      final out = img.decodeJpg(renderPage(jpg, f, 0))!;
      final p = out.getPixel(200, 20);
      expect(p.r, greaterThan(230), reason: f.name);
      expect((p.r - p.g).abs(), lessThan(8), reason: f.name);
      expect((p.r - p.b).abs(), lessThan(8), reason: f.name);
    }
  });

  test('otsuThreshold tách hai đỉnh', () {
    final data = List<int>.generate(1000, (i) => i.isEven ? 30 : 220);
    final t = otsuThreshold(Uint8List.fromList(data));
    expect(t, inInclusiveRange(30, 219));
  });
}
