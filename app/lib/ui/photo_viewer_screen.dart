import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/photo_library.dart';
import '../state/app_controller.dart';
import 'l10n.dart';
import 'memory_photo.dart';

/// 思い出の写真を大きく見る。横にめくり、つまんで拡大でき、右上から端末の写真ライブラリに保存する。
class PhotoViewerScreen extends ConsumerStatefulWidget {
  const PhotoViewerScreen({
    super.key,
    required this.photos,
    this.initialIndex = 0,
    this.detailBuilder,
  });

  final List<String> photos;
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
      final file = await ref
          .read(photoStoreProvider)
          .open(widget.photos[_index]);
      result = await ref.read(photoLibraryProvider).saveImage(file.path);
    } on Object {
      result = PhotoSaveResult.failed;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    messenger
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(switch (result) {
            PhotoSaveResult.saved => l.memoryPhotoSaved,
            PhotoSaveResult.denied => l.memoryPhotoSaveDenied,
            PhotoSaveResult.failed => l.memoryPhotoSaveFailed,
          }),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final count = widget.photos.length;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        titleTextStyle: Theme.of(context).textTheme.titleLarge
            ?.copyWith(color: Colors.white),
        title: Text(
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
          IconButton(
            key: const Key('photoViewer.save'),
            tooltip: l.memorySavePhotoTooltip,
            icon: const Icon(Icons.download_outlined),
            onPressed: _saving ? null : _save,
          ),
        ],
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
            child: Center(
              child: MemoryPhoto(widget.photos[i], fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }
}
