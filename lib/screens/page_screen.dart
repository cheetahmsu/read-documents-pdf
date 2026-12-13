import 'package:material_ui/material_ui.dart';

import '../models/document.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/page_thumb.dart';
import 'text_screen.dart';

/// Xem từng trang, đổi bộ lọc, xoay, xoá, xem chữ đã nhận dạng.
class PageScreen extends StatefulWidget {
  const PageScreen({
    super.key,
    required this.state,
    required this.document,
    this.initialIndex = 0,
  });

  final AppState state;
  final ScanDocument document;
  final int initialIndex;

  @override
  State<PageScreen> createState() => _PageScreenState();
}

class _PageScreenState extends State<PageScreen> {
  late final PageController _controller = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  AppState get state => widget.state;
  ScanDocument get doc => widget.document;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _delete(ScanPage page) async {
    if (!await confirm(context, 'Xoá trang?', 'Xoá trang ${_index + 1}.')) return;
    await state.deletePage(doc, page);
    if (!mounted) return;
    if (doc.pages.isEmpty) {
      Navigator.of(context).pop();
    } else {
      setState(() => _index = _index.clamp(0, doc.pages.length - 1));
    }
  }

  Future<void> _text(ScanPage page) async {
    try {
      if (!page.hasOcr) {
        final progress = ValueNotifier<(int, int)>((0, 1));
        final nav = Navigator.of(context);
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => ProgressDialog(progress: progress),
        );
        try {
          await state.recognizePage(doc, page);
        } finally {
          nav.pop();
        }
      }
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => TextScreen(state: state, document: doc, onlyPage: page),
      ));
    } catch (e) {
      if (mounted) showSnack(context, 'Không nhận dạng được chữ: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        if (doc.pages.isEmpty) return const Scaffold();
        final index = _index.clamp(0, doc.pages.length - 1);
        final page = doc.pages[index];
        final busy = state.busyPages.contains(page.id);
        return Scaffold(
          appBar: AppBar(
            title: Text('Trang ${index + 1}/${doc.pages.length}'),
            actions: [
              IconButton(
                tooltip: 'Xoay',
                icon: const Icon(Icons.rotate_right),
                onPressed: busy ? null : () => state.rotate(doc, page),
              ),
              IconButton(
                tooltip: 'Chữ trên trang',
                icon: const Icon(Icons.text_snippet_outlined),
                onPressed: busy ? null : () => _text(page),
              ),
              IconButton(
                tooltip: 'Xoá trang',
                icon: const Icon(Icons.delete_outline),
                onPressed: busy ? null : () => _delete(page),
              ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: doc.pages.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (context, i) {
                    final pg = doc.pages[i];
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        InteractiveViewer(
                          maxScale: 5,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: PageThumb(
                              file: state.store.renderedFile(doc, pg),
                              cacheWidth: 1600,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                        if (state.busyPages.contains(pg.id))
                          const Center(child: CircularProgressIndicator()),
                      ],
                    );
                  },
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SegmentedButton<PageFilter>(
                      showSelectedIcon: false,
                      segments: [
                        for (final f in PageFilter.values)
                          ButtonSegment(value: f, label: Text(f.label)),
                      ],
                      selected: {page.filter},
                      onSelectionChanged: busy ? null : (s) => state.setFilter(doc, page, s.first),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
