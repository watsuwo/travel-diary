import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/app_controller.dart';

/// 思い出の写真 (保存したパス) を表示する。手元になければ取ってくる (Firebase につないだ版)。
/// 開けなければ代わりの絵を出す。
class MemoryPhoto extends ConsumerStatefulWidget {
  const MemoryPhoto(this.path, {super.key, this.fit = BoxFit.cover});

  final String path;
  final BoxFit fit;

  @override
  ConsumerState<MemoryPhoto> createState() => _MemoryPhotoState();
}

class _MemoryPhotoState extends ConsumerState<MemoryPhoto> {
  late Future<File> _file = _open();

  Future<File> _open() => ref.read(photoStoreProvider).open(widget.path);

  @override
  void didUpdateWidget(MemoryPhoto old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _file = _open();
  }

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Center(child: Icon(Icons.broken_image_outlined)),
    );
    return FutureBuilder<File>(
      future: _file,
      builder: (context, snap) => switch (snap) {
        AsyncSnapshot(hasData: true, :final data?) => Image.file(
          data,
          fit: widget.fit,
          errorBuilder: (context, _, _) => placeholder,
        ),
        AsyncSnapshot(hasError: true) => placeholder,
        _ => ColoredBox(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
        ),
      },
    );
  }
}
