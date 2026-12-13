import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../export/pdf_writer.dart';
import '../models/document.dart';
import '../state/app_state.dart';

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<String?> askName(BuildContext context, {required String title, String initial = ''}) {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(hintText: 'Tên tài liệu'),
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Huỷ')),
        FilledButton(onPressed: () => Navigator.pop(ctx, controller.text), child: const Text('Lưu')),
      ],
    ),
  );
}

Future<bool> confirm(BuildContext context, String title, String message, {String action = 'Xoá'}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Huỷ')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
      ],
    ),
  );
  return ok ?? false;
}

String formatDate(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(t.day)}/${two(t.month)}/${t.year} ${two(t.hour)}:${two(t.minute)}';
}

/// Hộp thoại tiến trình nhận dạng chữ.
class ProgressDialog extends StatelessWidget {
  const ProgressDialog({super.key, required this.progress});

  final ValueNotifier<(int, int)> progress;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        content: ValueListenableBuilder<(int, int)>(
          valueListenable: progress,
          builder: (context, v, _) {
            final (done, total) = v;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(total == 0 ? 'Đang xử lý…' : 'Đang nhận dạng chữ trang ${done + 1 > total ? total : done + 1}/$total…'),
                const SizedBox(height: 16),
                LinearProgressIndicator(value: total == 0 ? null : done / total),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Chạy OCR (nếu cần) với hộp thoại tiến trình. Trả về false nếu lỗi.
Future<bool> runOcrWithProgress(
  BuildContext context,
  AppState state,
  ScanDocument doc, {
  bool force = false,
}) async {
  if (!force && !state.needsOcr(doc)) return true;
  final progress = ValueNotifier<(int, int)>((0, 0));
  final nav = Navigator.of(context);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => ProgressDialog(progress: progress),
  );
  try {
    await state.ensureOcr(doc, force: force, onProgress: (d, t) => progress.value = (d, t));
    return true;
  } catch (e) {
    if (context.mounted) showSnack(context, 'Không nhận dạng được chữ: $e');
    return false;
  } finally {
    nav.pop();
  }
}

/// Bảng chọn định dạng xuất, rồi xuất và mở bảng chia sẻ của hệ thống
/// (lưu vào Tệp, gửi Zalo, email…).
Future<void> showExportSheet(BuildContext context, AppState state, ScanDocument doc) async {
  if (doc.pages.isEmpty) {
    showSnack(context, 'Tài liệu chưa có trang nào');
    return;
  }
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  final choice = await showModalBottomSheet<(ExportFormat, PdfPaper)>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.picture_as_pdf_outlined),
            title: const Text('PDF'),
            subtitle: const Text('Trang theo khổ ảnh, tìm được chữ nếu đã nhận dạng'),
            onTap: () => Navigator.pop(ctx, (ExportFormat.pdf, PdfPaper.fit)),
          ),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: const Text('PDF khổ A4'),
            subtitle: const Text('Đặt ảnh vào giữa trang A4, tiện để in'),
            onTap: () => Navigator.pop(ctx, (ExportFormat.pdf, PdfPaper.a4)),
          ),
          ListTile(
            leading: const Icon(Icons.article_outlined),
            title: const Text('Word (.docx)'),
            subtitle: const Text('Nhận dạng chữ, mỗi trang là một trang Word'),
            onTap: () => Navigator.pop(ctx, (ExportFormat.word, PdfPaper.fit)),
          ),
          ListTile(
            leading: const Icon(Icons.table_chart_outlined),
            title: const Text('Excel (.xlsx)'),
            subtitle: const Text('Nhận dạng bảng, mỗi trang là một trang tính'),
            onTap: () => Navigator.pop(ctx, (ExportFormat.excel, PdfPaper.fit)),
          ),
          ListTile(
            leading: const Icon(Icons.notes),
            title: const Text('Văn bản (.txt)'),
            onTap: () => Navigator.pop(ctx, (ExportFormat.text, PdfPaper.fit)),
          ),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  final (format, paper) = choice;
  if (format != ExportFormat.pdf) {
    final ok = await runOcrWithProgress(context, state, doc);
    if (!ok || !context.mounted) return;
  }
  File file;
  try {
    file = await state.export(doc, format, paper: paper);
  } catch (e) {
    if (context.mounted) showSnack(context, 'Không xuất được file: $e');
    return;
  }
  await SharePlus.instance.share(ShareParams(
    files: [XFile(file.path)],
    subject: doc.name,
    sharePositionOrigin: origin,
  ));
}
