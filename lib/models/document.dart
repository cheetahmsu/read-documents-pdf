/// Image filter of a page.
enum PageFilter {
  original('Original'),
  auto('Enhance'),
  gray('Gray'),
  bw('B&W');

  const PageFilter(this.label);
  final String label;

  static PageFilter parse(String? name) => PageFilter.values.firstWhere(
        (f) => f.name == name,
        orElse: () => PageFilter.auto,
      );
}

/// A page of a document.
///
/// The page files live in the document folder:
/// - `<id>_src.<ext>`: cropped and flattened source image (from the scanner)
/// - `<id>_<version>.jpg`: filtered and rotated image, used for display and export
/// - `<id>.ocr.json`: text recognition result (if it has been run)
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

  /// File name of the source image in the document folder.
  final String source;
  PageFilter filter;

  /// Number of 90° clockwise turns (0..3).
  int quarterTurns;

  /// Bumped whenever the page image is re-rendered, to avoid stale image caches.
  int version;
  bool hasOcr;

  /// Text edited by the user. `null` means use the OCR result as is.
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

/// A document made of pages.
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

/// Default name of a new document, for example "Scan 2026-12-13 20:15".
String defaultDocumentName(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  return 'Scan ${t.year}-${two(t.month)}-${two(t.day)} '
      '${two(t.hour)}:${two(t.minute)}';
}
