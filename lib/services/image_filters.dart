import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../models/document.dart';

/// Cạnh dài tối đa của ảnh trang (pixel). 3000px cho khổ A4 ≈ 250 dpi,
/// đủ nét để in và để nhận dạng chữ.
const int maxPageSide = 3000;

/// Chất lượng JPEG cho ảnh trang.
const int pageJpegQuality = 85;

/// Đọc ảnh gốc, xoay, thu nhỏ và áp bộ lọc. Trả về JPEG.
///
/// Hàm thuần Dart, chạy được trong isolate (`Isolate.run`).
Uint8List renderPage(Uint8List sourceBytes, PageFilter filter, int quarterTurns) {
  var image = img.decodeImage(sourceBytes);
  if (image == null) {
    throw const FormatException('Không đọc được ảnh');
  }
  image = img.bakeOrientation(image);
  final turns = quarterTurns % 4;
  if (turns != 0) {
    image = img.copyRotate(image, angle: turns * 90);
  }
  final longSide = math.max(image.width, image.height);
  if (longSide > maxPageSide) {
    image = image.width >= image.height
        ? img.copyResize(image, width: maxPageSide, interpolation: img.Interpolation.average)
        : img.copyResize(image, height: maxPageSide, interpolation: img.Interpolation.average);
  }
  var out = applyFilter(image, filter);
  if (out.numChannels == 1) {
    // Bộ mã JPEG cần ảnh 3 kênh, ảnh xám 1 kênh sẽ bị ra màu đỏ.
    out = _grayToRgb(out);
  }
  return img.encodeJpg(out, quality: pageJpegQuality);
}

/// Áp bộ lọc lên ảnh (RGB). Trả về ảnh mới.
img.Image applyFilter(img.Image image, PageFilter filter) {
  if (filter == PageFilter.original) return image;

  final w = image.width;
  final h = image.height;
  final rgb = image.convert(numChannels: 3, format: img.Format.uint8)
      .getBytes(order: img.ChannelOrder.rgb);
  final gray = toGray(rgb, w, h);
  final bg = estimateBackground(gray, w, h);

  switch (filter) {
    case PageFilter.original:
      return image;
    case PageFilter.auto:
      final out = Uint8List(w * h * 3);
      for (var i = 0, p = 0; i < w * h; i++, p += 3) {
        final b = math.max(bg[i], 1);
        for (var c = 0; c < 3; c++) {
          out[p + c] = _whiten(rgb[p + c] * 255 ~/ b);
        }
      }
      return img.Image.fromBytes(
        width: w,
        height: h,
        bytes: out.buffer,
        numChannels: 3,
        order: img.ChannelOrder.rgb,
      );
    case PageFilter.gray:
      final out = normalizeGray(gray, bg);
      for (var i = 0; i < out.length; i++) {
        out[i] = _whiten(out[i]);
      }
      return _grayImage(out, w, h);
    case PageFilter.bw:
      final norm = normalizeGray(gray, bg);
      final t = otsuThreshold(norm);
      // Dịch ngưỡng lên một chút để nét chữ mảnh không bị mất.
      final threshold = math.min(t + 10, 235);
      final out = Uint8List(w * h);
      for (var i = 0; i < out.length; i++) {
        out[i] = norm[i] < threshold ? 0 : 255;
      }
      return _grayImage(out, w, h);
  }
}

/// Tăng tương phản phần sáng: giấy gần trắng thành trắng hẳn, chữ đậm hơn.
int _whiten(int v) {
  if (v >= 235) return 255;
  // Kéo giãn 0..235 thành 0..255 với đường cong nhẹ làm đậm phần tối.
  final x = v / 235.0;
  final y = math.pow(x, 1.25) * 255;
  return y.round().clamp(0, 255);
}

img.Image _grayImage(Uint8List g, int w, int h) => img.Image.fromBytes(
      width: w,
      height: h,
      bytes: g.buffer,
      numChannels: 1,
    );

img.Image _grayToRgb(img.Image gray) {
  final g = gray.getBytes();
  final rgb = Uint8List(g.length * 3);
  for (var i = 0, p = 0; i < g.length; i++, p += 3) {
    rgb[p] = g[i];
    rgb[p + 1] = g[i];
    rgb[p + 2] = g[i];
  }
  return img.Image.fromBytes(
    width: gray.width,
    height: gray.height,
    bytes: rgb.buffer,
    numChannels: 3,
    order: img.ChannelOrder.rgb,
  );
}

Uint8List toGray(Uint8List rgb, int w, int h) {
  final g = Uint8List(w * h);
  for (var i = 0, p = 0; i < g.length; i++, p += 3) {
    g[i] = (rgb[p] * 77 + rgb[p + 1] * 150 + rgb[p + 2] * 29) >> 8;
  }
  return g;
}

/// Chia độ sáng mỗi điểm cho độ sáng nền giấy quanh nó: xoá bóng và vết ố.
Uint8List normalizeGray(Uint8List gray, Uint8List bg) {
  final out = Uint8List(gray.length);
  for (var i = 0; i < gray.length; i++) {
    final b = math.max(bg[i], 1);
    out[i] = math.min(255, gray[i] * 255 ~/ b);
  }
  return out;
}

/// Ước lượng màu nền giấy ở từng điểm.
///
/// Thu nhỏ ảnh xám, lấy giá trị sáng nhất trong lân cận (xoá chữ tối),
/// làm mờ, rồi phóng lại kích thước gốc bằng nội suy song tuyến.
Uint8List estimateBackground(Uint8List gray, int w, int h) {
  const cell = 16;
  final sw = math.max(1, (w / cell).ceil());
  final sh = math.max(1, (h / cell).ceil());

  // 1. Mỗi ô lấy phân vị sáng (gần max nhưng bỏ điểm nhiễu): dùng trung bình
  //    của nửa sáng hơn bằng cách lấy max của trung bình từng hàng nhỏ.
  var small = Float64List(sw * sh);
  for (var cy = 0; cy < sh; cy++) {
    final y0 = cy * cell;
    final y1 = math.min(h, y0 + cell);
    for (var cx = 0; cx < sw; cx++) {
      final x0 = cx * cell;
      final x1 = math.min(w, x0 + cell);
      var best = 0;
      for (var y = y0; y < y1; y++) {
        final row = y * w;
        for (var x = x0; x < x1; x++) {
          final v = gray[row + x];
          if (v > best) best = v;
        }
      }
      small[cy * sw + cx] = best.toDouble();
    }
  }

  // 2. Giãn nở (max) để phủ qua các vùng chữ đậm/ảnh lớn hơn một ô.
  for (var pass = 0; pass < 2; pass++) {
    small = _maxFilter(small, sw, sh);
  }
  // 3. Làm mờ cho mượt.
  for (var pass = 0; pass < 3; pass++) {
    small = _boxBlur(small, sw, sh);
  }

  // 4. Phóng về kích thước gốc.
  final bg = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    final fy = ((y + 0.5) / cell - 0.5).clamp(0.0, sh - 1.0);
    final y0 = fy.floor();
    final y1 = math.min(sh - 1, y0 + 1);
    final ty = fy - y0;
    for (var x = 0; x < w; x++) {
      final fx = ((x + 0.5) / cell - 0.5).clamp(0.0, sw - 1.0);
      final x0 = fx.floor();
      final x1 = math.min(sw - 1, x0 + 1);
      final tx = fx - x0;
      final top = small[y0 * sw + x0] * (1 - tx) + small[y0 * sw + x1] * tx;
      final bot = small[y1 * sw + x0] * (1 - tx) + small[y1 * sw + x1] * tx;
      bg[y * w + x] = (top * (1 - ty) + bot * ty).round().clamp(0, 255);
    }
  }
  return bg;
}

Float64List _maxFilter(Float64List src, int w, int h) {
  final out = Float64List(src.length);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var m = 0.0;
      for (var dy = -1; dy <= 1; dy++) {
        final yy = y + dy;
        if (yy < 0 || yy >= h) continue;
        for (var dx = -1; dx <= 1; dx++) {
          final xx = x + dx;
          if (xx < 0 || xx >= w) continue;
          final v = src[yy * w + xx];
          if (v > m) m = v;
        }
      }
      out[y * w + x] = m;
    }
  }
  return out;
}

Float64List _boxBlur(Float64List src, int w, int h) {
  final out = Float64List(src.length);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var sum = 0.0;
      var n = 0;
      for (var dy = -1; dy <= 1; dy++) {
        final yy = y + dy;
        if (yy < 0 || yy >= h) continue;
        for (var dx = -1; dx <= 1; dx++) {
          final xx = x + dx;
          if (xx < 0 || xx >= w) continue;
          sum += src[yy * w + xx];
          n++;
        }
      }
      out[y * w + x] = sum / n;
    }
  }
  return out;
}

/// Ngưỡng Otsu trên ảnh xám.
int otsuThreshold(Uint8List gray) {
  final hist = List<int>.filled(256, 0);
  for (final v in gray) {
    hist[v]++;
  }
  final total = gray.length;
  var sumAll = 0.0;
  for (var i = 0; i < 256; i++) {
    sumAll += i * hist[i];
  }
  var sumB = 0.0;
  var wB = 0;
  var best = 0.0;
  var threshold = 128;
  for (var t = 0; t < 256; t++) {
    wB += hist[t];
    if (wB == 0) continue;
    final wF = total - wB;
    if (wF == 0) break;
    sumB += t * hist[t];
    final mB = sumB / wB;
    final mF = (sumAll - sumB) / wF;
    final between = wB * wF * (mB - mF) * (mB - mF);
    if (between > best) {
      best = between;
      threshold = t;
    }
  }
  return threshold;
}
