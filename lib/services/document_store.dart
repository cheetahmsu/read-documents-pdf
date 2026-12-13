import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:path/path.dart' as p;

import '../models/document.dart';
import '../models/ocr.dart';
import 'image_filters.dart';

/// Stores documents in the app's private folder: one sub-folder per document
/// with a `doc.json` file and the page images. Nothing leaves the device.
class DocumentStore {
  DocumentStore(this.root);

  /// Root folder that holds the documents.
  final Directory root;

  static final _rand = Random();

  static String newId() {
    final t = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final r = _rand.nextInt(1 << 30).toRadixString(36);
    return '$t$r';
  }

  Directory dirOf(ScanDocument d) => Directory(p.join(root.path, d.id));

  File fileOf(ScanDocument d, String name) => File(p.join(root.path, d.id, name));

  File renderedFile(ScanDocument d, ScanPage page) => fileOf(d, page.renderedName);

  Future<List<ScanDocument>> loadAll() async {
    if (!await root.exists()) return [];
    final docs = <ScanDocument>[];
    await for (final e in root.list()) {
      if (e is! Directory) continue;
      final f = File(p.join(e.path, 'doc.json'));
      if (!await f.exists()) continue;
      try {
        final json = jsonDecode(await f.readAsString()) as Map;
        docs.add(ScanDocument.fromJson(json.cast<String, Object?>()));
      } catch (_) {
        // Skip a broken document instead of failing to start the app.
      }
    }
    docs.sort((a, b) => b.updated.compareTo(a.updated));
    return docs;
  }

  Future<void> save(ScanDocument d) async {
    final dir = dirOf(d);
    await dir.create(recursive: true);
    final tmp = File(p.join(dir.path, 'doc.json.tmp'));
    await tmp.writeAsString(jsonEncode(d.toJson()), flush: true);
    await tmp.rename(p.join(dir.path, 'doc.json'));
  }

  Future<ScanDocument> create(String name) async {
    final now = DateTime.now();
    final d = ScanDocument(id: newId(), name: name, created: now, updated: now);
    await save(d);
    return d;
  }

  Future<void> delete(ScanDocument d) async {
    final dir = dirOf(d);
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  /// Copies a scanned image into the document and renders the filtered page.
  Future<ScanPage> addPage(
    ScanDocument d,
    String imagePath, {
    PageFilter filter = PageFilter.auto,
  }) async {
    await dirOf(d).create(recursive: true);
    final id = newId();
    var ext = p.extension(imagePath).toLowerCase();
    if (ext.isEmpty) ext = '.jpg';
    final source = '${id}_src$ext';
    await File(imagePath).copy(fileOf(d, source).path);
    final page = ScanPage(id: id, source: source, filter: filter);
    await render(d, page, bumpVersion: false);
    d.pages.add(page);
    d.updated = DateTime.now();
    await save(d);
    return page;
  }

  /// Re-renders the page image with the current filter and rotation.
  Future<void> render(ScanDocument d, ScanPage page, {bool bumpVersion = true}) async {
    final old = renderedFile(d, page);
    final bytes = await fileOf(d, page.source).readAsBytes();
    final filter = page.filter;
    final turns = page.quarterTurns;
    final out = await Isolate.run(() => renderPage(bytes, filter, turns));
    if (bumpVersion) page.version++;
    await renderedFile(d, page).writeAsBytes(out, flush: true);
    if (bumpVersion && old.path != renderedFile(d, page).path && await old.exists()) {
      await old.delete();
    }
  }

  Future<void> deletePage(ScanDocument d, ScanPage page) async {
    d.pages.remove(page);
    for (final name in [page.source, page.renderedName, page.ocrName]) {
      final f = fileOf(d, name);
      if (await f.exists()) await f.delete();
    }
    d.updated = DateTime.now();
    await save(d);
  }

  Future<OcrPage?> loadOcr(ScanDocument d, ScanPage page) async {
    if (!page.hasOcr) return null;
    final f = fileOf(d, page.ocrName);
    if (!await f.exists()) return null;
    final json = jsonDecode(await f.readAsString()) as Map;
    return OcrPage.fromJson(json.cast<String, Object?>());
  }

  Future<void> saveOcr(ScanDocument d, ScanPage page, OcrPage ocr) async {
    await fileOf(d, page.ocrName).writeAsString(jsonEncode(ocr.toJson()), flush: true);
    page.hasOcr = true;
    page.editedText = null;
    d.updated = DateTime.now();
    await save(d);
  }

  /// Clears old OCR results (after a rotation the coordinates are wrong).
  Future<void> clearOcr(ScanDocument d, ScanPage page) async {
    final f = fileOf(d, page.ocrName);
    if (await f.exists()) await f.delete();
    page.hasOcr = false;
    page.editedText = null;
  }

  /// Temporary folder for exported files that are about to be shared.
  Future<Directory> exportDir() async {
    final dir = Directory(p.join(root.parent.path, 'exports'));
    if (await dir.exists()) {
      // Remove old exports.
      await for (final e in dir.list()) {
        try {
          await e.delete(recursive: true);
        } catch (_) {}
      }
    } else {
      await dir.create(recursive: true);
    }
    return dir;
  }
}

/// Safe file name from a document name (keeps accented letters).
String safeFileName(String name) {
  final s = name
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '-')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (s.isEmpty) return 'Document';
  return s.length > 80 ? s.substring(0, 80).trim() : s;
}
