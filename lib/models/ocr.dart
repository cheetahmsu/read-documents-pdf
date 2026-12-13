import 'dart:ui' show Rect;

/// Kết quả nhận dạng chữ của một trang, tách khỏi kiểu dữ liệu của ML Kit
/// để lưu thành JSON và để xuất Word/Excel/PDF mà không cần chạy OCR lại.
class OcrWord {
  OcrWord(this.text, this.rect);

  final String text;
  final Rect rect;

  Map<String, Object?> toJson() => {'t': text, 'r': _rectToJson(rect)};

  factory OcrWord.fromJson(Map<String, Object?> j) =>
      OcrWord(j['t'] as String, _rectFromJson(j['r']));
}

class OcrLine {
  OcrLine(this.text, this.rect, this.words);

  final String text;
  final Rect rect;
  final List<OcrWord> words;

  Map<String, Object?> toJson() => {
        't': text,
        'r': _rectToJson(rect),
        'w': [for (final w in words) w.toJson()],
      };

  factory OcrLine.fromJson(Map<String, Object?> j) => OcrLine(
        j['t'] as String,
        _rectFromJson(j['r']),
        [
          for (final w in (j['w'] as List? ?? const []))
            OcrWord.fromJson((w as Map).cast<String, Object?>()),
        ],
      );
}

class OcrBlock {
  OcrBlock(this.rect, this.lines);

  final Rect rect;
  final List<OcrLine> lines;

  /// Các dòng trong một khối nối lại thành một đoạn văn.
  String get paragraph => lines.map((l) => l.text.trim()).join(' ').trim();

  Map<String, Object?> toJson() => {
        'r': _rectToJson(rect),
        'l': [for (final l in lines) l.toJson()],
      };

  factory OcrBlock.fromJson(Map<String, Object?> j) => OcrBlock(
        _rectFromJson(j['r']),
        [
          for (final l in (j['l'] as List? ?? const []))
            OcrLine.fromJson((l as Map).cast<String, Object?>()),
        ],
      );
}

class OcrPage {
  OcrPage({
    required this.width,
    required this.height,
    required this.blocks,
  });

  /// Kích thước ảnh (pixel) mà toạ độ các khối chữ dựa theo.
  final int width;
  final int height;
  final List<OcrBlock> blocks;

  Iterable<OcrLine> get lines => blocks.expand((b) => b.lines);

  bool get isEmpty => blocks.every((b) => b.lines.isEmpty);

  /// Văn bản mặc định: mỗi khối là một đoạn, các đoạn cách nhau một dòng trống.
  String get text => blocks
      .map((b) => b.paragraph)
      .where((p) => p.isNotEmpty)
      .join('\n\n');

  Map<String, Object?> toJson() => {
        'w': width,
        'h': height,
        'b': [for (final b in blocks) b.toJson()],
      };

  factory OcrPage.fromJson(Map<String, Object?> j) => OcrPage(
        width: (j['w'] as num).toInt(),
        height: (j['h'] as num).toInt(),
        blocks: [
          for (final b in (j['b'] as List? ?? const []))
            OcrBlock.fromJson((b as Map).cast<String, Object?>()),
        ],
      );
}

List<double> _rectToJson(Rect r) => [
      _round(r.left),
      _round(r.top),
      _round(r.right),
      _round(r.bottom),
    ];

double _round(double v) => (v * 10).roundToDouble() / 10;

Rect _rectFromJson(Object? v) {
  final l = (v as List).cast<num>();
  return Rect.fromLTRB(
    l[0].toDouble(),
    l[1].toDouble(),
    l[2].toDouble(),
    l[3].toDouble(),
  );
}
