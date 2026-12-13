import 'dart:io';

import 'package:material_ui/material_ui.dart';

/// Page thumbnail with a thin paper-like border.
class PageThumb extends StatelessWidget {
  const PageThumb({super.key, required this.file, this.cacheWidth = 400, this.fit = BoxFit.cover});

  final File file;
  final int cacheWidth;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        color: Colors.white,
      ),
      child: Image.file(
        file,
        key: ValueKey(file.path),
        fit: fit,
        cacheWidth: cacheWidth,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const Center(child: Icon(Icons.broken_image_outlined)),
      ),
    );
  }
}
