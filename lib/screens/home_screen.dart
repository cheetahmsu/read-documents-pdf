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
      if (mounted) showSnack(context, 'Could not open the scanner: $e');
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
    final name = await askName(context, title: 'Rename', initial: doc.name);
    if (name != null) await state.rename(doc, name);
  }

  Future<void> _delete(ScanDocument doc) async {
    if (await confirm(context, 'Delete document?', '"${doc.name}" and its ${_pages(doc.pages.length)} will be deleted. This cannot be undone.')) {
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
                    decoration: const InputDecoration(hintText: 'Search documents', border: InputBorder.none),
                    onChanged: (v) => setState(() => _query = v),
                  )
                : const Text('Doc Scanner'),
            actions: [
              IconButton(
                tooltip: _searching ? 'Close search' : 'Search',
                icon: Icon(_searching ? Icons.close : Icons.search),
                onPressed: () => setState(() {
                  _searching = !_searching;
                  _query = '';
                }),
              ),
              IconButton(
                tooltip: 'About',
                icon: const Icon(Icons.info_outline),
                onPressed: () => showAboutDialog(
                  context: context,
                  applicationName: 'Doc Scanner',
                  applicationLegalese: '© 2026 cheetahmsu',
                  children: const [
                    SizedBox(height: 12),
                    Text('Everything (edge detection, flattening, text recognition, PDF, Word and Excel export) '
                        'runs on your device. The app never sends your images or documents anywhere.'),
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
                                        Text('${_pages(d.pages.length)} · ${formatDate(d.updated)}',
                                            style: Theme.of(context).textTheme.bodySmall),
                                      ],
                                    ),
                                  ),
                                  PopupMenuButton<String>(
                                    tooltip: 'Options',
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
                                      PopupMenuItem(value: 'share', child: Text('Export & share')),
                                      PopupMenuItem(value: 'rename', child: Text('Rename')),
                                      PopupMenuItem(value: 'delete', child: Text('Delete')),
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
                      tooltip: 'Import photos',
                      onPressed: () => _scan(ScanSource.gallery),
                      child: const Icon(Icons.photo_library_outlined),
                    ),
                    const SizedBox(height: 12),
                    FloatingActionButton.extended(
                      heroTag: 'camera',
                      onPressed: () => _scan(ScanSource.camera),
                      icon: const Icon(Icons.document_scanner_outlined),
                      label: const Text('Scan'),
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
            Text(searching ? 'No matching documents' : 'No documents yet',
                style: theme.textTheme.titleLarge),
            if (!searching) ...[
              const SizedBox(height: 8),
              const Text(
                'Tap Scan to capture a paper document. The app finds the edges, crops and '
                'flattens the page, then exports PDF, Word or Excel. Everything runs on your '
                'device, no internet needed.',
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String _pages(int n) => n == 1 ? '1 page' : '$n pages';
