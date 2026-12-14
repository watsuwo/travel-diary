import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/photo_store.dart';
import '../state/app_controller.dart';
import '../state/refresh.dart';
import 'l10n.dart';

/// 思い出の写真 (保存したパス) を表示する。手元になければ取ってくる (Firebase につないだ版)。
/// 開けなければ代わりの絵を出す。
class MemoryPhoto extends ConsumerStatefulWidget {
  const MemoryPhoto(
    this.path, {
    super.key,
    this.fit = BoxFit.cover,
    this.cacheWidth,
  });

  final String path;
  final BoxFit fit;

  /// 縮めて読み込む幅 (画素)。一覧の小さな 1 枚に使う。null ならもとの大きさ。
  final int? cacheWidth;

  @override
  ConsumerState<MemoryPhoto> createState() => _MemoryPhotoState();
}

class _MemoryPhotoState extends ConsumerState<MemoryPhoto> {
  late Future<File> _file = _open();

  /// 開けなかったか (引っ張って更新したときに、これだけを取り直す)。
  var _failed = false;
  late int _retry = ref.read(photoRetryProvider);

  Future<File> _open() {
    _failed = false;
    final file = ref.read(photoStoreProvider).open(widget.path);
    file.then(
      (_) {},
      onError: (Object _) {
        _failed = true;
      },
    );
    return file;
  }

  @override
  void didUpdateWidget(MemoryPhoto old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _file = _open();
  }

  @override
  Widget build(BuildContext context) {
    final retry = ref.watch(photoRetryProvider);
    if (retry != _retry) {
      _retry = retry;
      if (_failed) _file = _open();
    }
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
          cacheWidth: widget.cacheWidth,
          errorBuilder: (context, _, _) => placeholder,
        ),
        // 鍵がこの端末にないときは、壊れた絵ではなく鍵の絵を出す (設定の「写真の鍵」で入れる)
        AsyncSnapshot(error: PhotoKeyMissingException()) => Semantics(
          label: context.l10n.photoLockedLabel,
          child: ColoredBox(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: const Center(child: Icon(Icons.lock_outline)),
          ),
        ),
        AsyncSnapshot(hasError: true) => placeholder,
        _ => ColoredBox(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
        ),
      },
    );
  }
}
