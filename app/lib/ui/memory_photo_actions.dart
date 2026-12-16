// 思い出の写真を、まとめて端末に保存する・共有する (docs/DESIGN.md「09 思い出の写真: まとめて保存・共有・削除」)。
// 相手の写真は手元にないので取ってくる。時間がかかるので、進み具合と「やめる」をダイアログで出す。
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/photo_library.dart';
import '../data/photo_picker.dart';
import '../data/share_files.dart';
import '../domain/models.dart';
import '../state/app_controller.dart';
import '../state/photo_activity.dart';
import 'format.dart';
import 'l10n.dart';

/// 思い出に足す写真を選ぶ。選べるのは [maxMemoryPhotos] から [current] (いまの枚数) を引いた残りまで
/// (docs/DESIGN.md「09 思い出の写真: 500 枚まで・送っている進み具合」)。
/// 残りがなければ選ぶ画面を開かずに知らせ、選ぶ画面が上限を守らなかったら残りまでに切り詰めて知らせる。
Future<List<String>> pickMemoryPhotos(
  BuildContext context,
  WidgetRef ref, {
  required int current,
}) async {
  final l = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  void tell(String text) => messenger
    ..removeCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
  final room = maxMemoryPhotos - current;
  if (room <= 0) {
    tell(l.memoryPhotosFull(maxMemoryPhotos));
    return const [];
  }
  final picked = await ref.read(photoPickerProvider)(limit: room);
  if (picked.length <= room) return picked;
  tell(l.memoryPhotosTrimmed(maxMemoryPhotos, room));
  return picked.take(room).toList();
}

/// 写真を選んで、思い出 [memoryId] に足す (docs/DESIGN.md「10 思い出の写真: 足す・消すときの進み具合」)。
/// 選ぶ画面を開いたときから、写真が並ぶまで「写真を準備しています」を出す (選ぶ画面に隠れて見えないが、
/// 閉じたあと、写真を縮めて取り込むあいだ見える)。写真が並んだら返す (サーバーに届くのは待たない)。
/// 足した枚数を返す (何も選ばなかったら 0)。
Future<int> addPhotosToMemory(
  BuildContext context,
  WidgetRef ref,
  String memoryId,
) async {
  final memory = ref.read(appControllerProvider).value?.memoryById(memoryId);
  if (memory == null) return 0;
  final endPreparing = ref
      .read(photoActivityProvider.notifier)
      .startPreparing(memoryId);
  try {
    final picked = await pickMemoryPhotos(
      context,
      ref,
      current: memory.photos.length,
    );
    if (picked.isEmpty) return 0;
    // 選んでいるあいだに相手が変えたかもしれないので、今の思い出に足す
    final current = ref.read(appControllerProvider).value?.memoryById(memoryId);
    if (current == null) return 0;
    final shown = Completer<void>();
    final write = ref
        .read(appControllerProvider.notifier)
        .addMemoryPhotos(current, picked, onLocal: shown.complete);
    await Future.any([shown.future, write]);
    // サーバーに届くのは待たない (圏外でも画面を止めない)。失敗は今までどおり外に知らせる
    unawaited(
      write.then(
        (_) {},
        onError: (Object e, StackTrace s) =>
            Zone.current.handleUncaughtError(e, s),
      ),
    );
    return picked.length;
  } finally {
    endPreparing();
  }
}

/// 端末に保存する写真の日時。思い出の日の正午から、思い出の中の順に 1 秒ずつずらす
/// (カメラロールで、おでかけの日の写真として、残した順に並ぶように)。
DateTime memoryPhotoTakenAt(Memory memory, String photo) {
  final index = memory.photos.indexOf(photo);
  final d = memory.date;
  return DateTime(d.year, d.month, d.day, 12, 0, index < 0 ? 0 : index);
}

/// [photos] を端末の写真ライブラリに保存し、結果をスナックバーで知らせる。保存できた写真を返す
/// (やめた・保存できなかった写真は、選んだままにして、もう一度試せるようにするため)。
Future<Set<String>> saveMemoryPhotos(
  BuildContext context,
  WidgetRef ref,
  Memory memory,
  List<String> photos,
) async {
  if (photos.isEmpty) return const {};
  final l = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final store = ref.read(photoStoreProvider);
  final library = ref.read(photoLibraryProvider);
  final done = <String>{};
  var failed = 0;
  var denied = false;
  await _withProgress(
    context,
    total: photos.length,
    label: l.memoryPhotosSaving,
    run: (progress) async {
      for (final photo in photos) {
        if (progress.cancelled) break;
        PhotoSaveResult result;
        try {
          final file = await store.open(photo);
          result = await library.saveImage(
            file.path,
            takenAt: memoryPhotoTakenAt(memory, photo),
          );
        } on Object {
          result = PhotoSaveResult.failed;
        }
        switch (result) {
          case PhotoSaveResult.saved:
            done.add(photo);
          case PhotoSaveResult.failed:
            failed++;
          case PhotoSaveResult.denied:
            // 許されていなければ、残りも保存できないので止める
            denied = true;
        }
        if (denied) break;
        progress.done.value++;
      }
    },
  );
  // 写真のアプリでは思い出の日の写真として並ぶので、どの日として保存したかを伝える (今日の写真を探しても見つからない)
  final date = formatDate(l, memory.date);
  final saved = done.length;
  messenger
    ..removeCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(switch ((denied, saved, failed)) {
          (true, _, _) => l.memoryPhotoSaveDenied,
          (_, 0, > 0) => l.memoryPhotoSaveFailed,
          (_, _, > 0) => l.memoryPhotosSavedPartly(saved, failed),
          (_, 1, _) when photos.length == 1 => l.memoryPhotoSaved(date),
          _ => l.memoryPhotosSavedCount(date, saved),
        }),
      ),
    );
  return done;
}

/// [photos] を OS の共有シートで渡す。手元にない写真は先に取ってくる。
/// [origin] は iPad で共有シートを出す位置。
Future<void> shareMemoryPhotos(
  BuildContext context,
  WidgetRef ref,
  List<String> photos, {
  Rect? origin,
}) async {
  if (photos.isEmpty) return;
  final l = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final store = ref.read(photoStoreProvider);
  final paths = <String>[];
  var cancelled = false;
  await _withProgress(
    context,
    total: photos.length,
    label: l.memoryPhotosPreparing,
    run: (progress) async {
      for (final photo in photos) {
        if (progress.cancelled) break;
        try {
          paths.add((await store.open(photo)).path);
        } on Object {
          // 取ってこられなかった写真は飛ばし、ほかを渡す
        }
        progress.done.value++;
      }
      cancelled = progress.cancelled;
    },
  );
  if (cancelled) return;
  if (paths.isEmpty) {
    messenger
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l.memoryPhotosOpenFailed)));
    return;
  }
  await ref.read(shareFilesProvider)(paths, origin);
  // 取ってこられずに飛ばした写真があれば、黙って減らさずに伝える
  final skipped = photos.length - paths.length;
  if (skipped > 0) {
    messenger
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(l.memoryPhotosShareSkipped(skipped))),
      );
  }
}

/// 押したボタンの位置 (iPad で共有シートを出す位置)。
Rect? originOf(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

class _Progress {
  final done = ValueNotifier(0);
  var cancelled = false;
}

/// 1 枚ずつ進む処理のあいだ、進み具合と「やめる」をダイアログで出す。
/// 1 枚だけなら、すぐ終わるのでダイアログは出さない。
Future<void> _withProgress(
  BuildContext context, {
  required int total,
  required String Function(int done, int total) label,
  required Future<void> Function(_Progress progress) run,
}) async {
  final progress = _Progress();
  if (total <= 1) {
    await run(progress);
    return;
  }
  final navigator = Navigator.of(context, rootNavigator: true);
  final l = context.l10n;
  var open = true;
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: AlertDialog(
          key: const Key('memoryPhotos.progress'),
          content: ValueListenableBuilder(
            valueListenable: progress.done,
            builder: (context, done, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(label(done, total)),
                const SizedBox(height: 16),
                LinearProgressIndicator(value: done / total),
              ],
            ),
          ),
          actions: [
            TextButton(
              key: const Key('memoryPhotos.progress.cancel'),
              onPressed: () {
                progress.cancelled = true;
                open = false;
                Navigator.of(context).pop();
              },
              child: Text(l.commonCancel),
            ),
          ],
        ),
      ),
    ).whenComplete(() => open = false),
  );
  try {
    await run(progress);
  } finally {
    // (done は消さない。閉じる途中のダイアログがまだ見ている)
    if (open) navigator.pop();
  }
}
