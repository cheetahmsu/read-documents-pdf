import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;

import '../models/ocr.dart';

/// Nhận dạng chữ ngay trên máy bằng ML Kit (bộ chữ Latin, có tiếng Việt).
/// Mô hình được đóng gói sẵn trong app nên chạy được khi không có mạng.
abstract class OcrEngine {
  Future<OcrPage> recognize(File image);
  Future<void> dispose();
}

class MlKitOcrEngine implements OcrEngine {
  TextRecognizer? _recognizer;

  @override
  Future<OcrPage> recognize(File image) async {
    final recognizer = _recognizer ??= TextRecognizer(script: TextRecognitionScript.latin);
    final result = await recognizer.processImage(InputImage.fromFile(image));

    final size = await _imageSize(image);
    return OcrPage(
      width: size.$1,
      height: size.$2,
      blocks: [
        for (final b in result.blocks)
          OcrBlock(b.boundingBox, [
            for (final l in b.lines)
              OcrLine(l.text, l.boundingBox, [
                for (final e in l.elements) OcrWord(e.text, e.boundingBox),
              ]),
          ]),
      ],
    );
  }

  Future<(int, int)> _imageSize(File f) async {
    final bytes = await f.readAsBytes();
    final decoder = img.findDecoderForData(bytes);
    final info = decoder?.startDecode(bytes);
    if (info == null) throw const FormatException('Không đọc được kích thước ảnh');
    return (info.width, info.height);
  }

  @override
  Future<void> dispose() async {
    await _recognizer?.close();
    _recognizer = null;
  }
}
