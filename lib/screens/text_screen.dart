import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/document.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

/// Chữ đã nhận dạng của tài liệu (hoặc một trang), sửa được.
/// Bản đã sửa được dùng khi xuất Word và văn bản.
class TextScreen extends StatefulWidget {
  const TextScreen({super.key, required this.state, required this.document, this.onlyPage});

  final AppState state;
  final ScanDocument document;
  final ScanPage? onlyPage;

  @override
  State<TextScreen> createState() => _TextScreenState();
}

class _TextScreenState extends State<TextScreen> {
  final Map<ScanPage, TextEditingController> _controllers = {};
  final Set<ScanPage> _dirty = {};
  bool _loading = true;

  List<ScanPage> get _pages =>
      widget.onlyPage != null ? [widget.onlyPage!] : widget.document.pages;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    for (final p in _pages) {
      final text = await widget.state.pageText(widget.document, p);
      _controllers[p] = TextEditingController(text: text)
        ..addListener(() => _dirty.add(p));
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    for (final p in _dirty) {
      await widget.state.setPageText(widget.document, p, _controllers[p]!.text);
    }
    _dirty.clear();
  }

  @override
  void dispose() {
    _save();
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  String get _allText => [for (final p in _pages) _controllers[p]?.text ?? ''].join('\n\n');

  @override
  Widget build(BuildContext context) {
    final doc = widget.document;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.onlyPage != null
            ? 'Chữ trang ${doc.pages.indexOf(widget.onlyPage!) + 1}'
            : 'Chữ đã nhận dạng'),
        actions: [
          IconButton(
            tooltip: 'Sao chép tất cả',
            icon: const Icon(Icons.copy_all_outlined),
            onPressed: _loading
                ? null
                : () async {
                    await Clipboard.setData(ClipboardData(text: _allText));
                    if (context.mounted) showSnack(context, 'Đã sao chép');
                  },
          ),
          if (widget.onlyPage == null)
            Builder(
              builder: (btnContext) => IconButton(
                tooltip: 'Xuất và chia sẻ',
                icon: const Icon(Icons.ios_share),
                onPressed: _loading
                    ? null
                    : () async {
                        await _save();
                        if (btnContext.mounted) await showExportSheet(btnContext, widget.state, doc);
                      },
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                for (final p in _pages) ...[
                  if (widget.onlyPage == null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                      child: Text('Trang ${doc.pages.indexOf(p) + 1}',
                          style: Theme.of(context).textTheme.titleSmall),
                    ),
                  TextField(
                    controller: _controllers[p],
                    maxLines: null,
                    minLines: 4,
                    keyboardType: TextInputType.multiline,
                    decoration: InputDecoration(
                      border: const OutlineInputBorder(),
                      hintText: 'Không thấy chữ trên trang này',
                      helperText: p.editedText != null ? 'Đã sửa' : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
    );
  }
}
