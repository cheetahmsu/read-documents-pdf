import 'package:material_ui/material_ui.dart';

import '../models/document.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/page_thumb.dart';
import 'page_screen.dart';
import 'text_screen.dart';

class DocumentScreen extends StatefulWidget {
  const DocumentScreen({super.key, required this.state, required this.document});

  final AppState state;
  final ScanDocument document;

  @override
  State<DocumentScreen> createState() => _DocumentScreenState();
}

class _DocumentScreenState extends State<DocumentScreen> {
  bool _adding = false;
  bool _reordering = false;

  AppState get state => widget.state;
  ScanDocument get doc => widget.document;

  Future<void> _add(ScanSource source) async {
    setState(() => _adding = true);
    try {
      final n = await state.addPages(doc, source);
      if (n > 0 && mounted) showSnack(context, n == 1 ? 'Added 1 page' : 'Added $n pages');
    } catch (e) {
      if (mounted) showSnack(context, 'Could not add pages: $e');
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<void> _rename() async {
    final name = await askName(context, title: 'Rename', initial: doc.name);
    if (name != null) await state.rename(doc, name);
  }

  Future<void> _openText({bool force = false}) async {
    if (doc.pages.isEmpty) return;
    final ok = await runOcrWithProgress(context, state, doc, force: force);
    if (!ok || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => TextScreen(state: state, document: doc),
    ));
  }

  Future<void> _deleteDoc() async {
    if (await confirm(context, 'Delete document?', '"${doc.name}" and all its pages will be deleted. This cannot be undone.')) {
      await state.deleteDocument(doc);
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: GestureDetector(
              onTap: _rename,
              child: Text(doc.name, overflow: TextOverflow.ellipsis),
            ),
            actions: _reordering
                ? [
                    TextButton(
                      onPressed: () => setState(() => _reordering = false),
                      child: const Text('Done'),
                    ),
                  ]
                : [
                    IconButton(
                      tooltip: 'Recognize text',
                      icon: const Icon(Icons.text_snippet_outlined),
                      onPressed: doc.pages.isEmpty ? null : _openText,
                    ),
                    Builder(
                      builder: (btnContext) => IconButton(
                        tooltip: 'Export & share',
                        icon: const Icon(Icons.ios_share),
                        onPressed: doc.pages.isEmpty ? null : () => showExportSheet(btnContext, state, doc),
                      ),
                    ),
                    PopupMenuButton<String>(
                      onSelected: (v) {
                        switch (v) {
                          case 'gallery':
                            _add(ScanSource.gallery);
                          case 'reorder':
                            setState(() => _reordering = true);
                          case 'rename':
                            _rename();
                          case 'reocr':
                            _openText(force: true);
                          case 'delete':
                            _deleteDoc();
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'gallery', child: Text('Add pages from photos')),
                        if (doc.pages.length > 1)
                          const PopupMenuItem(value: 'reorder', child: Text('Reorder pages')),
                        const PopupMenuItem(value: 'rename', child: Text('Rename')),
                        if (doc.pages.isNotEmpty)
                          const PopupMenuItem(value: 'reocr', child: Text('Recognize text again')),
                        const PopupMenuItem(value: 'delete', child: Text('Delete document')),
                      ],
                    ),
                  ],
          ),
          body: doc.pages.isEmpty
              ? const Center(child: Text('No pages yet. Tap Add page to scan.'))
              : _reordering
                  ? _ReorderList(state: state, doc: doc)
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 200,
                        childAspectRatio: 0.72,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                      ),
                      itemCount: doc.pages.length,
                      itemBuilder: (context, i) {
                        final page = doc.pages[i];
                        return GestureDetector(
                          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                            builder: (_) => PageScreen(state: state, document: doc, initialIndex: i),
                          )),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              PageThumb(file: state.store.renderedFile(doc, page), fit: BoxFit.contain),
                              if (state.busyPages.contains(page.id))
                                const ColoredBox(
                                  color: Colors.black26,
                                  child: Center(child: CircularProgressIndicator()),
                                ),
                              Positioned(
                                left: 6,
                                bottom: 6,
                                child: _Badge(text: '${i + 1}'),
                              ),
                              if (page.hasOcr)
                                const Positioned(
                                  right: 6,
                                  bottom: 6,
                                  child: _Badge(icon: Icons.text_fields),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
          floatingActionButton: _reordering
              ? null
              : FloatingActionButton.extended(
                  onPressed: _adding ? null : () => _add(ScanSource.camera),
                  icon: _adding
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.add_a_photo_outlined),
                  label: const Text('Add page'),
                ),
        );
      },
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({this.text, this.icon});
  final String? text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(10),
      ),
      child: icon != null
          ? Icon(icon, size: 14, color: Colors.white)
          : Text(text ?? '', style: const TextStyle(color: Colors.white, fontSize: 12)),
    );
  }
}

class _ReorderList extends StatelessWidget {
  const _ReorderList({required this.state, required this.doc});
  final AppState state;
  final ScanDocument doc;

  @override
  Widget build(BuildContext context) {
    return ReorderableListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: doc.pages.length,
      onReorderItem: (a, b) => state.reorder(doc, a, b),
      itemBuilder: (context, i) {
        final page = doc.pages[i];
        return Card(
          key: ValueKey(page.id),
          child: ListTile(
            leading: SizedBox(
              width: 40,
              height: 56,
              child: PageThumb(file: state.store.renderedFile(doc, page), cacheWidth: 120),
            ),
            title: Text('Page ${i + 1}'),
            trailing: const Icon(Icons.drag_handle),
          ),
        );
      },
    );
  }
}
