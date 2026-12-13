import 'dart:typed_data';

import 'package:pdf/pdf.dart';

import '../models/ocr.dart';

/// One page to write to the PDF.
class PdfPageInput {
  PdfPageInput({
    required this.jpeg,
    required this.width,
    required this.height,
    this.ocr,
  });

  /// Page image as JPEG (cropped, filtered, rotated).
  final Uint8List jpeg;
  final int width;
  final int height;

  /// If set, the text is placed invisibly over the image so it can be
  /// searched, selected and copied in a PDF reader.
  final OcrPage? ocr;
}

/// Paper size for PDF export.
enum PdfPaper {
  /// Page has the image's aspect ratio, A4 width.
  fit('Fit image'),

  /// Image centred on an A4 page (portrait or landscape) with a small margin.
  a4('A4');

  const PdfPaper(this.label);
  final String label;
}

/// Writes a PDF from the page images. [fontData] is a TrueType font that
/// covers Vietnamese, needed for the OCR text layer.
Future<Uint8List> buildPdf(
  List<PdfPageInput> pages, {
  required String title,
  ByteData? fontData,
  PdfPaper paper = PdfPaper.fit,
}) async {
  final doc = PdfDocument();
  PdfInfo(
    doc,
    title: title,
    creator: 'Doc Scanner (cheetahmsu)',
    producer: 'Doc Scanner',
  );
  PdfTtfFont? font;
  if (fontData != null && pages.any((p) => p.ocr != null && !p.ocr!.isEmpty)) {
    font = PdfTtfFont(doc, fontData);
  }

  const a4W = 595.28;
  const a4H = 841.89;
  for (final p in pages) {
    final landscape = p.width > p.height;
    double pageW;
    double pageH;
    double imgX;
    double imgY;
    double imgW;
    double imgH;
    if (paper == PdfPaper.fit) {
      pageW = landscape ? a4H : a4W;
      pageH = pageW * p.height / p.width;
      imgX = 0;
      imgY = 0;
      imgW = pageW;
      imgH = pageH;
    } else {
      pageW = landscape ? a4H : a4W;
      pageH = landscape ? a4W : a4H;
      const margin = 18.0;
      final s = [
        (pageW - 2 * margin) / p.width,
        (pageH - 2 * margin) / p.height,
      ].reduce((a, b) => a < b ? a : b);
      imgW = p.width * s;
      imgH = p.height * s;
      imgX = (pageW - imgW) / 2;
      imgY = (pageH - imgH) / 2;
    }

    final page = PdfPage(doc, pageFormat: PdfPageFormat(pageW, pageH));
    final g = page.getGraphics();
    final image = PdfImage.file(doc, bytes: p.jpeg);
    g.drawImage(image, imgX, imgY, imgW, imgH);

    final ocr = p.ocr;
    if (font != null && ocr != null && ocr.width > 0 && ocr.height > 0) {
      final sx = imgW / ocr.width;
      final sy = imgH / ocr.height;
      for (final line in ocr.lines) {
        final text = line.text.trim();
        if (text.isEmpty) continue;
        final r = line.rect;
        final size = r.height * sy * 0.85;
        if (size <= 0.5) continue;
        final metrics = font.stringMetrics(text);
        final natural = metrics.advanceWidth * size;
        final targetW = r.width * sx;
        final scale = natural > 0 ? (targetW / natural).clamp(0.2, 5.0) : 1.0;
        // PDF origin is bottom-left; put the baseline near the bottom of the box.
        final x = imgX + r.left * sx;
        final y = imgY + imgH - r.bottom * sy + r.height * sy * 0.2;
        g.drawString(
          font,
          size,
          text,
          x,
          y,
          scale: scale,
          mode: PdfTextRenderingMode.invisible,
        );
      }
    }
  }
  return doc.save();
}
