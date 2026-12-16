import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/photo_library.dart';
import '../state/app_controller.dart';
import 'confirm.dart';
import 'format.dart';
import 'l10n.dart';
import 'memory_photo.dart';
import 'memory_photo_actions.dart';

/// 思い出の写真を大きく見る。横にめくり、つまんで拡大できる。見ている 1 枚の操作 (端末に保存・共有・削除) は
/// 下のバーに置く (iOS の写真と同じ。指が届きやすく、削除は左右の端に離して押しまちがえにくくする)。
class PhotoViewerScreen extends ConsumerStatefulWidget {
  const PhotoViewerScreen({
    super.key,
    required this.memoryId,
    this.initialIndex = 0,
    this.detailBuilder,
  });

  /// 写真の思い出。消したあとも今の写真を出すよう、思い出をその場で読む。
  final String memoryId;
  final int initialIndex;

  /// アルバムから開いたときに、この写真が属する思い出へ移る。
  final WidgetBuilder? detailBuilder;

  @override
  ConsumerState<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends ConsumerState<PhotoViewerScreen> {
  late final _controller = PageController(initialPage: widget.initialIndex);
  late var _index = widget.initialIndex;
  var _saving = false;
  var _deleting = false;

  List<String> get _photos =>
      ref
          .read(appControllerProvider)
          .value
          ?.memoryById(widget.memoryId)
          ?.photos ??
      const [];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    PhotoSaveResult result;
    try {
      // 手元になければ取ってくる (相手の写真)
      final photo = _photos[_index];
      final file = await ref.read(photoStoreProvider).open(photo);
      final memory = ref
          .read(appControllerProvider)
          .value
          ?.memoryById(widget.memoryId);
      result = await ref
          .read(photoLibraryProvider)
          .saveImage(
            file.path,
            takenAt: memory == null ? null : memoryPhotoTakenAt(memory, photo),
          );
    } on Object {
      result = PhotoSaveResult.failed;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    final memory = ref
        .read(appControllerProvider)
        .value
        ?.memoryById(widget.memoryId);
    final date = memory == null ? '' : formatMemoryDates(l, memory);
    messenger
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(switch (result) {
            PhotoSaveResult.saved => l.memoryPhotoSaved(date),
            PhotoSaveResult.denied => l.memoryPhotoSaveDenied,
            PhotoSaveResult.failed => l.memoryPhotoSaveFailed,
          }),
        ),
      );
  }

  /// 見ている 1 枚を、確かめてから消す。最後の 1 枚なら、画面を閉じる。
  Future<void> _delete() async {
    final l = context.l10n;
    final memory = ref
        .read(appControllerProvider)
        .value
        ?.memoryById(widget.memoryId);
    if (memory == null || _index >= memory.photos.length) return;
    final photo = memory.photos[_index];
    if (!await confirmDelete(
      context,
      title: l.memoryPhotoDeleteTitle,
      body: l.memoryPhotosDeleteBody,
    )) {
      return;
    }
    if (!mounted) return;
    setState(() => _deleting = true);
    try {
      await ref
          .read(appControllerProvider.notifier)
          .removeMemoryPhoto(memory, photo);
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
    if (!mounted) return;
    final left = memory.photos.length - 1;
    if (left == 0) {
      Navigator.of(context).pop();
    } else if (_index >= left) {
      setState(() => _index = left - 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final photos =
        ref
            .watch(appControllerProvider)
            .value
            ?.memoryById(widget.memoryId)
            ?.photos ??
        const <String>[];
    final count = photos.length;
    if (_index >= count && count > 0) _index = count - 1;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        titleTextStyle: Theme.of(context).textTheme.titleLarge
            ?.copyWith(color: Colors.white),
        title: count == 0
            ? null
            : Text(
                l.memoryPhotoCounter(_index + 1, count),
                key: const Key('photoViewer.counter'),
              ),
        actions: [
          if (widget.detailBuilder case final detail?)
            IconButton(
              key: const Key('photoViewer.memory'),
              tooltip: l.browseMemoryViewEntry,
              icon: const Icon(Icons.menu_book_outlined),
              onPressed: () => Navigator.of(context)
                  .pushReplacement(MaterialPageRoute<void>(builder: detail)),
            ),
        ],
      ),
      bottomNavigationBar: count == 0
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: IconButtonTheme(
                  data: IconButtonThemeData(
                    style: IconButton.styleFrom(
                      foregroundColor: Colors.white,
                      minimumSize: const Size(56, 56),
                    ),
                  ),
                  child: Row(
                    children: [
                      Builder(
                        builder: (button) => IconButton(
                          key: const Key('photoViewer.share'),
                          tooltip: l.memorySharePhotoTooltip,
                          icon: Icon(Icons.adaptive.share),
                          onPressed: () => shareMemoryPhotos(context, ref, [
                            photos[_index],
                          ], origin: originOf(button)),
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        key: const Key('photoViewer.save'),
                        tooltip: l.memorySavePhotoTooltip,
                        icon: const Icon(Icons.download_outlined),
                        onPressed: _saving ? null : _save,
                      ),
                      const Spacer(),
                      IconButton(
                        key: const Key('photoViewer.delete'),
                        tooltip: l.commonDeleteTooltip,
                        icon: const Icon(Icons.delete_outline),
                        onPressed: _deleting ? null : _delete,
                      ),
                    ],
                  ),
                ),
              ),
            ),
      body: PageView.builder(
        key: const Key('photoViewer.pages'),
        controller: _controller,
        itemCount: count,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (context, i) => Semantics(
          image: true,
          label: l.memoryPhotoLabel(i + 1, count),
          child: InteractiveViewer(
            maxScale: 5,
            child: Center(child: MemoryPhoto(photos[i], fit: BoxFit.contain)),
          ),
        ),
      ),
    );
  }
}
