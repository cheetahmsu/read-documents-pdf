/// Bộ lọc ảnh cho một trang.
enum PageFilter {
  original('Gốc'),
  auto('Làm rõ'),
  gray('Xám'),
  bw('Đen trắng');

  const PageFilter(this.label);
  final String label;

  static PageFilter parse(String? name) => PageFilter.values.firstWhere(
        (f) => f.name == name,
        orElse: () => PageFilter.auto,
      );
}

/// Một trang trong tài liệu.
///
/// Các file của trang nằm trong thư mục của tài liệu:
/// - `<id>_src.<ext>`: ảnh gốc đã cắt viền và làm phẳng (từ máy quét)
/// - `<id>_<version>.jpg`: ảnh đã áp bộ lọc và xoay, dùng để hiển thị và xuất
/// - `<id>.ocr.json`: kết quả nhận dạng chữ (nếu đã chạy)
class ScanPage {
  ScanPage({
    required this.id,
    required this.source,
    this.filter = PageFilter.auto,
    this.quarterTurns = 0,
    this.version = 0,
    this.hasOcr = false,
    this.editedText,
  });

  final String id;

  /// Tên file ảnh gốc trong thư mục tài liệu.
  final String source;
  PageFilter filter;

  /// Số lần xoay 90° theo chiều kim đồng hồ (0..3).
  int quarterTurns;

  /// Tăng mỗi khi ảnh hiển thị được tạo lại, để không dính bộ nhớ đệm ảnh cũ.
  int version;
  bool hasOcr;

  /// Văn bản người dùng đã sửa. `null` nghĩa là dùng kết quả OCR nguyên bản.
  String? editedText;

  String get renderedName => '${id}_$version.jpg';
  String get ocrName => '$id.ocr.json';

  Map<String, Object?> toJson() => {
        'id': id,
        'source': source,
        'filter': filter.name,
        'turns': quarterTurns,
        'version': version,
        'ocr': hasOcr,
        if (editedText != null) 'text': editedText,
      };

  factory ScanPage.fromJson(Map<String, Object?> j) => ScanPage(
        id: j['id'] as String,
        source: j['source'] as String,
        filter: PageFilter.parse(j['filter'] as String?),
        quarterTurns: (j['turns'] as num?)?.toInt() ?? 0,
        version: (j['version'] as num?)?.toInt() ?? 0,
        hasOcr: j['ocr'] as bool? ?? false,
        editedText: j['text'] as String?,
      );
}

/// Một tài liệu gồm nhiều trang.
class ScanDocument {
  ScanDocument({
    required this.id,
    required this.name,
    required this.created,
    required this.updated,
    List<ScanPage>? pages,
  }) : pages = pages ?? [];

  final String id;
  String name;
  final DateTime created;
  DateTime updated;
  final List<ScanPage> pages;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'created': created.toIso8601String(),
        'updated': updated.toIso8601String(),
        'pages': [for (final p in pages) p.toJson()],
      };

  factory ScanDocument.fromJson(Map<String, Object?> j) => ScanDocument(
        id: j['id'] as String,
        name: j['name'] as String,
        created: DateTime.parse(j['created'] as String),
        updated: DateTime.parse(j['updated'] as String),
        pages: [
          for (final p in (j['pages'] as List? ?? const []))
            ScanPage.fromJson((p as Map).cast<String, Object?>()),
        ],
      );
}

/// Tên mặc định cho tài liệu mới, ví dụ "Tài liệu 13-12-2026 20:15".
String defaultDocumentName(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  return 'Tài liệu ${two(t.day)}-${two(t.month)}-${t.year} '
      '${two(t.hour)}:${two(t.minute)}';
}
