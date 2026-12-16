import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/data/photo_store.dart';
import 'package:odekake_techo/state/app_controller.dart';
import 'package:odekake_techo/state/photo_activity.dart';

class _Store extends LocalPhotoStore {
  _Store(super.root);
  final progress = ValueNotifier<Map<String, PhotoUploadProgress>>(const {});
  @override
  ValueListenable<Map<String, PhotoUploadProgress>> get uploads => progress;
}

void main() {
  late _Store store;
  late ProviderContainer c;

  setUp(() {
    store = _Store(Directory.systemTemp.createTempSync('photos'));
    c = ProviderContainer(
      overrides: [photoStoreProvider.overrideWithValue(store)],
    );
  });
  tearDown(() {
    c.dispose();
    store.root.deleteSync(recursive: true);
  });

  PhotoActivityKind? kindOf(String id) =>
      c.read(photoActivityProvider)[id]?.kind;

  testWidgets('準備しているあいだは、送っているより先に「準備しています」を出す。続けて足しても、両方終わるまで出す', (t) async {
    final activity = c.read(photoActivityProvider.notifier);
    final end1 = activity.startPreparing('m1');
    final end2 = activity.startPreparing('m1');
    store.progress.value = {'m1': const PhotoUploadProgress(done: 0, total: 3)};
    expect(kindOf('m1'), PhotoActivityKind.preparing);
    end1();
    end1(); // 2 回呼んでも 1 回分
    expect(kindOf('m1'), PhotoActivityKind.preparing);
    end2();
    expect(kindOf('m1'), PhotoActivityKind.sending);
    expect(c.read(photoActivityProvider)['m1']?.total, 3);
  });

  testWidgets('送れていない写真があれば、送れない (枚数つき)', (t) async {
    c.read(photoActivityProvider);
    store.progress.value = {
      'm1': const PhotoUploadProgress(done: 1, total: 4, stalled: true),
    };
    expect(
      c.read(photoActivityProvider)['m1'],
      const PhotoActivity(kind: PhotoActivityKind.stalled, count: 3),
    );
  });

  testWidgets('削除がしばらく届かなければ「インターネットにつながったら」にし、届いたら「削除しました」を 3 秒出す', (t) async {
    final write = Completer<void>();
    final done = c
        .read(photoActivityProvider.notifier)
        .trackDelete('m1', 2, write.future);
    expect(kindOf('m1'), PhotoActivityKind.deleting);
    await t.pump(photoActivityDeleteStall);
    expect(kindOf('m1'), PhotoActivityKind.deleteStalled);
    write.complete();
    await done;
    expect(kindOf('m1'), PhotoActivityKind.deleted);
    expect(c.read(photoActivityProvider)['m1']?.count, 2);
    await t.pump(photoActivityDoneDuration);
    expect(kindOf('m1'), isNull);
  });

  testWidgets('削除の書き込みが断られたら、知らせを消して失敗を返す', (t) async {
    final done = c
        .read(photoActivityProvider.notifier)
        .trackDelete('m1', 1, Future.error(StateError('断られた')));
    await expectLater(done, throwsStateError);
    expect(kindOf('m1'), isNull);
  });
}
