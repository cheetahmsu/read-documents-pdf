import 'package:material_ui/material_ui.dart';

import '../models/document.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/page_thumb.dart';
import 'document_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.state});

  final AppState state;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _query = '';
  bool _searching = false;
  bool _importing = false;

  AppState get state => widget.state;

  Future<void> _scan(ScanSource source) async {
    setState(() => _importing = true);
    try {
      final doc = await state.scanNew(source);
      if (doc != null && mounted) _open(doc);
    } catch (e) {
      if (mounted) showSnack(context, 'Không mở được máy quét: $e');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  void _open(ScanDocument doc) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => DocumentScreen(state: state, document: doc),
    ));
  }

  Future<void> _rename(ScanDocument doc) async {
    final name = await askName(context, title: 'Đổi tên', initial: doc.name);
    if (name != null) await state.rename(doc, name);
  }

  Future<void> _delete(ScanDocument doc) async {
    if (await confirm(context, 'Xoá tài liệu?', 'Xoá "${doc.name}" và ${doc.pages.length} trang. Không khôi phục được.')) {
      await state.deleteDocument(doc);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final q = _query.trim().toLowerCase();
        final docs = q.isEmpty
            ? state.documents
            : state.documents.where((d) => d.name.toLowerCase().contains(q)).toList();
        return Scaffold(
          appBar: AppBar(
            title: _searching
                ? TextField(
                    autofocus: true,
                    decoration: const InputDecoration(hintText: 'Tìm tài liệu', border: InputBorder.none),
                    onChanged: (v) => setState(() => _query = v),
                  )
                : const Text('Quét Tài Liệu'),
            actions: [
              IconButton(
                tooltip: _searching ? 'Đóng tìm kiếm' : 'Tìm kiếm',
                icon: Icon(_searching ? Icons.close : Icons.search),
                onPressed: () => setState(() {
                  _searching = !_searching;
                  _query = '';
                }),
              ),
              IconButton(
                tooltip: 'Giới thiệu',
                icon: const Icon(Icons.info_outline),
                onPressed: () => showAboutDialog(
                  context: context,
                  applicationName: 'Quét Tài Liệu',
                  applicationLegalese: '© 2026 cheetahmsu',
                  children: const [
                    SizedBox(height: 12),
                    Text('Mọi xử lý (cắt viền, làm phẳng, nhận dạng chữ, tạo PDF, Word, Excel) '
                        'đều chạy ngay trên máy. App không gửi ảnh hay tài liệu đi đâu.'),
                  ],
                ),
              ),
            ],
          ),
          body: !state.loaded
              ? const Center(child: CircularProgressIndicator())
              : docs.isEmpty
                  ? _Empty(searching: q.isNotEmpty)
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 120),
                      itemCount: docs.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        final d = docs[i];
                        return Card(
                          clipBehavior: Clip.antiAlias,
                          margin: EdgeInsets.zero,
                          child: InkWell(
                            onTap: () => _open(d),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 56,
                                    height: 72,
                                    child: d.pages.isEmpty
                                        ? const ColoredBox(color: Colors.black12)
                                        : PageThumb(file: state.store.renderedFile(d, d.pages.first), cacheWidth: 160),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(d.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context).textTheme.titleMedium),
                                        const SizedBox(height: 4),
                                        Text('${d.pages.length} trang · ${formatDate(d.updated)}',
                                            style: Theme.of(context).textTheme.bodySmall),
                                      ],
                                    ),
                                  ),
                                  PopupMenuButton<String>(
                                    tooltip: 'Tuỳ chọn',
                                    onSelected: (v) {
                                      switch (v) {
                                        case 'share':
                                          showExportSheet(context, state, d);
                                        case 'rename':
                                          _rename(d);
                                        case 'delete':
                                          _delete(d);
                                      }
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(value: 'share', child: Text('Xuất và chia sẻ')),
                                      PopupMenuItem(value: 'rename', child: Text('Đổi tên')),
                                      PopupMenuItem(value: 'delete', child: Text('Xoá')),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
          floatingActionButton: _importing
              ? const FloatingActionButton(onPressed: null, child: CircularProgressIndicator())
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    FloatingActionButton.small(
                      heroTag: 'gallery',
                      tooltip: 'Chọn ảnh có sẵn',
                      onPressed: () => _scan(ScanSource.gallery),
                      child: const Icon(Icons.photo_library_outlined),
                    ),
                    const SizedBox(height: 12),
                    FloatingActionButton.extended(
                      heroTag: 'camera',
                      onPressed: () => _scan(ScanSource.camera),
                      icon: const Icon(Icons.document_scanner_outlined),
                      label: const Text('Quét'),
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.searching});
  final bool searching;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(searching ? Icons.search_off : Icons.document_scanner_outlined,
                size: 72, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(searching ? 'Không tìm thấy tài liệu' : 'Chưa có tài liệu nào',
                style: theme.textTheme.titleLarge),
            if (!searching) ...[
              const SizedBox(height: 8),
              const Text(
                'Bấm Quét để chụp giấy tờ. App tự tìm viền, cắt và làm phẳng trang, '
                'rồi xuất ra PDF, Word hoặc Excel. Mọi thứ chạy ngay trên máy, không cần mạng.',
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
