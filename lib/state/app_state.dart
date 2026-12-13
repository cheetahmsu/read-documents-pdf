import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

import '../export/office_writer.dart';
import '../export/pdf_writer.dart';
import '../export/table_builder.dart';
import '../models/document.dart';
import '../models/ocr.dart';
import '../services/document_store.dart';
import '../services/ocr_service.dart';

enum ScanSource { camera, gallery }

/// Opens the document scanner and returns the paths of the cropped, flattened
/// images, or `null` if the user cancels.
typedef ScanFunction = Future<List<String>?> Function(ScanSource source);

enum ExportFormat {
  pdf('PDF', 'pdf'),
  word('Word', 'docx'),
  excel('Excel', 'xlsx'),
  text('Text', 'txt');

  const ExportFormat(this.label, this.extension);
  final String label;
  final String extension;
}

class AppState extends ChangeNotifier {
  AppState({
    required this.store,
    required this.ocr,
    required this.scan,
    Future<ByteData> Function()? loadFont,
  }) : _loadFont = loadFont ?? (() => rootBundle.load('assets/fonts/NotoSans-Regular.ttf'));

  final DocumentStore store;
  final OcrEngine ocr;
  final ScanFunction scan;
  final Future<ByteData> Function() _loadFont;

  List<ScanDocument> documents = [];
  bool loaded = false;

  Future<void> load() async {
    documents = await store.loadAll();
    loaded = true;
    notifyListeners();
  }

  void _touch(ScanDocument d) {
    d.updated = DateTime.now();
    documents
      ..remove(d)
      ..insert(0, d);
  }

  /// Scans a new document. Returns `null` if the user cancels.
  Future<ScanDocument?> scanNew(ScanSource source) async {
    final paths = await scan(source);
    if (paths == null || paths.isEmpty) return null;
    final d = await store.create(defaultDocumentName(DateTime.now()));
    documents.insert(0, d);
    notifyListeners();
    await _importPaths(d, paths);
    return d;
  }

  /// Adds pages to an existing document. Returns the number of pages added.
  Future<int> addPages(ScanDocument d, ScanSource source) async {
    final paths = await scan(source);
    if (paths == null || paths.isEmpty) return 0;
    await _importPaths(d, paths);
    return paths.length;
  }

  Future<void> _importPaths(ScanDocument d, List<String> paths) async {
    for (final path in paths) {
      await store.addPage(d, path);
      notifyListeners();
      try {
        final f = File(path);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
    _touch(d);
    await store.save(d);
    notifyListeners();
  }

  Future<void> rename(ScanDocument d, String name) async {
    final n = name.trim();
    if (n.isEmpty || n == d.name) return;
    d.name = n;
    _touch(d);
    await store.save(d);
    notifyListeners();
  }

  Future<void> deleteDocument(ScanDocument d) async {
    documents.remove(d);
    notifyListeners();
    await store.delete(d);
  }

  Future<void> deletePage(ScanDocument d, ScanPage page) async {
    await store.deletePage(d, page);
    _touch(d);
    notifyListeners();
  }

  /// Moves the page at [oldIndex] to [newIndex] (counted after removing it).
  Future<void> reorder(ScanDocument d, int oldIndex, int newIndex) async {
    final page = d.pages.removeAt(oldIndex);
    d.pages.insert(newIndex, page);
    _touch(d);
    notifyListeners();
    await store.save(d);
  }

  /// Pages whose image is being processed (to show a spinner).
  final Set<String> busyPages = {};

  Future<void> _rerender(ScanDocument d, ScanPage page) async {
    busyPages.add(page.id);
    notifyListeners();
    try {
      await store.render(d, page);
      _touch(d);
      await store.save(d);
    } finally {
      busyPages.remove(page.id);
      notifyListeners();
    }
  }

  Future<void> setFilter(ScanDocument d, ScanPage page, PageFilter filter) async {
    if (page.filter == filter) return;
    page.filter = filter;
    await _rerender(d, page);
  }

  Future<void> rotate(ScanDocument d, ScanPage page) async {
    page.quarterTurns = (page.quarterTurns + 1) % 4;
    // Old text coordinates are wrong after a rotation.
    await store.clearOcr(d, page);
    await _rerender(d, page);
  }

  // ---------------------------------------------------------------------------
  // Text recognition
  // ---------------------------------------------------------------------------

  Future<OcrPage> recognizePage(ScanDocument d, ScanPage page) async {
    final result = await ocr.recognize(store.renderedFile(d, page));
    await store.saveOcr(d, page, result);
    notifyListeners();
    return result;
  }

  /// Runs OCR on pages without a result. [onProgress] gets (done, total).
  Future<void> ensureOcr(
    ScanDocument d, {
    void Function(int done, int total)? onProgress,
    bool force = false,
  }) async {
    final todo = [for (final pg in d.pages) if (force || !pg.hasOcr) pg];
    for (var i = 0; i < todo.length; i++) {
      onProgress?.call(i, todo.length);
      await recognizePage(d, todo[i]);
    }
    onProgress?.call(todo.length, todo.length);
  }

  bool needsOcr(ScanDocument d) => d.pages.any((pg) => !pg.hasOcr);

  Future<String> pageText(ScanDocument d, ScanPage page) async {
    if (page.editedText != null) return page.editedText!;
    final o = await store.loadOcr(d, page);
    return o?.text ?? '';
  }

  Future<void> setPageText(ScanDocument d, ScanPage page, String text) async {
    final original = (await store.loadOcr(d, page))?.text ?? '';
    page.editedText = text == original ? null : text;
    _touch(d);
    await store.save(d);
  }

  // ---------------------------------------------------------------------------
  // Export
  // ---------------------------------------------------------------------------

  /// Exports the document to a file. Word, Excel and Text need [ensureOcr]
  /// first. In a PDF, pages with OCR get an invisible text layer.
  Future<File> export(
    ScanDocument d,
    ExportFormat format, {
    PdfPaper paper = PdfPaper.fit,
  }) async {
    final dir = await store.exportDir();
    final out = File(p.join(dir.path, '${safeFileName(d.name)}.${format.extension}'));
    final Uint8List bytes;
    switch (format) {
      case ExportFormat.pdf:
        final inputs = <PdfPageInput>[];
        for (final page in d.pages) {
          final jpeg = await store.renderedFile(d, page).readAsBytes();
          final info = img.JpegDecoder().startDecode(jpeg);
          if (info == null) continue;
          inputs.add(PdfPageInput(
            jpeg: jpeg,
            width: info.width,
            height: info.height,
            ocr: await store.loadOcr(d, page),
          ));
        }
        final font = inputs.any((i) => i.ocr != null) ? await _loadFont() : null;
        bytes = await buildPdf(inputs, title: d.name, fontData: font, paper: paper);
      case ExportFormat.word:
        bytes = buildDocx([for (final page in d.pages) await pageText(d, page)], title: d.name);
      case ExportFormat.excel:
        final sheets = <Sheet>[];
        for (var i = 0; i < d.pages.length; i++) {
          final page = d.pages[i];
          final o = await store.loadOcr(d, page);
          List<List<String>> rows;
          if (o == null) {
            // No text positions: one row per line, columns split on tabs.
            rows = [
              for (final line in (await pageText(d, page)).split('\n'))
                if (line.trim().isNotEmpty) line.split('\t'),
            ];
          } else {
            rows = buildTable(o);
          }
          sheets.add(Sheet('Page ${i + 1}', rows));
        }
        bytes = buildXlsx(sheets);
      case ExportFormat.text:
        final parts = [for (final page in d.pages) await pageText(d, page)];
        // BOM so Windows Notepad reads accented text correctly.
        bytes = Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(parts.join('\n\n'))]);
    }
    await out.writeAsBytes(bytes, flush: true);
    return out;
  }

  @override
  void dispose() {
    ocr.dispose();
    super.dispose();
  }
}
