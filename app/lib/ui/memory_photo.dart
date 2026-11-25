import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/app_controller.dart';

/// 思い出の写真 (相対パス) を表示する。ファイルがなければ代わりの絵を出す。
class MemoryPhoto extends ConsumerWidget {
  const MemoryPhoto(this.relativePath, {super.key, this.fit = BoxFit.cover});

  final String relativePath;
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final file = ref.watch(photoStoreProvider).resolve(relativePath);
    return Image.file(
      file,
      fit: fit,
      errorBuilder: (context, _, _) => ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: const Center(child: Icon(Icons.broken_image_outlined)),
      ),
    );
  }
}
