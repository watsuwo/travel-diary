// 画面カタログ: M (思い出)。
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:odekake_techo/ui/app_mark.dart';

import 'package:material_ui/material_ui.dart' show Key, OutlinedButton;
import 'package:odekake_techo/data/photo_store.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/map_view.dart';

import 'support.dart';

void registerM(IntegrationTestWidgetsFlutterBinding b) {
  Future<void> memories(Cat c, {AppData? data}) async {
    await c.start(data: data ?? catalogData());
    await c.tapTab('思い出');
  }

  Future<void> open(Cat c, String title) async {
    await memories(c);
    await c.tap(find.text(title));
  }

  // ── 一覧・絞り込み・検索・並べ替え ──
  catalogTest(b, 'M01', (c) async {
    await memories(c);
    await c.shot('M01');
  });
  catalogTest(b, 'M32', (c) async {
    await memories(c);
    await c.shot('M32');
  }, dark: true);
  catalogTest(b, 'M02', (c) async {
    await memories(c);
    await c.tapKey('memories.years');
    await c.shot('M02');
  });
  catalogTest(b, 'M03', (c) async {
    await memories(c);
    await c.tapKey('memories.years');
    await c.tapKey('sheet.option.2');
    await c.shot('M03');
  });
  catalogTest(b, 'M04', (c) async {
    await memories(c);
    await c.tapKey('memories.sort');
    await c.shot('M04');
  });
  catalogTest(b, 'M05', (c) async {
    await memories(c);
    await c.tapKey('memories.sort');
    await c.tapKey('sheet.option.1');
    await c.shot('M05');
  });
  catalogTest(b, 'M06', (c) async {
    await memories(c);
    await c.enter('list.search', '水族館');
    await c.shot('M06');
  });
  catalogTest(b, 'M07', (c) async {
    await memories(c);
    await c.enter('list.search', '存在しない思い出');
    await c.shot('M07');
  });
  catalogTest(b, 'M29', (c) async {
    await memories(c);
    await c.tapKey('memories.years');
    await c.tapKey('sheet.option.1');
    await c.enter('list.search', '高尾山');
    await c.shot('M29');
  });
  catalogTest(b, 'M30', (c) async {
    await memories(c);
    await c.tapKey('memories.years');
    await c.tapKey('sheet.option.1');
    await c.enter('list.search', '高尾山');
    await c.tapKey('list.filterClear');
    await c.shot('M30');
  });
  catalogTest(b, 'M28', (c) async {
    await memories(c, data: catalogData().copyWith(memories: []));
    await c.shot('M28');
  });

  // ── 地図・アルバム ──
  catalogTest(b, 'M08', (c) async {
    await memories(c);
    await c.tapText('地図');
    await c.shot('M08', wait: 4);
  });
  catalogTest(b, 'M09', (c) async {
    await memories(c);
    await c.tapText('アルバム');
    await c.shot('M09');
  });
  catalogTest(b, 'M10', (c) async {
    await memories(c);
    await c.tapText('アルバム');
    await c.tapKey('memories.album.0');
    await c.shot('M10');
  });
  catalogTest(b, 'M22', (c) async {
    await memories(c);
    await c.enter('list.search', '雨の日の映画');
    await c.tapText('アルバム');
    await c.shot('M22');
  });
  catalogTest(b, 'M23', (c) async {
    await memories(c);
    await c.enter('list.search', '雨の日の映画');
    await c.tapText('地図');
    await c.shot('M23');
  });
  catalogTest(b, 'M31', (c) async {
    await memories(c);
    await c.tapText('地図');
    await c.settle(seconds: 3);
    // 地図のピンは押せないので、ピンを押したときの動きを呼ぶ (江の島の水族館に思い出が 2 つ)
    final map = c.t.widget<GoogleMapView>(find.byType(GoogleMapView));
    map.config.onPinTap!('aquarium');
    await c.settle();
    await c.shot('M31', wait: 1);
  });

  // ── 詳細・編集・削除 ──
  catalogTest(b, 'M11', (c) async {
    await memories(c);
    await c.tapText('アルバム');
    await c.tapKey('memories.album.0');
    await c.tapKey('photoViewer.memory');
    await c.shot('M11');
  });
  catalogTest(b, 'M12', (c) async {
    await memories(c);
    await c.tapText('アルバム');
    await c.tapKey('memories.album.0');
    await c.tapKey('photoViewer.memory');
    await c.scrollToEnd();
    await c.shot('M12');
  });
  catalogTest(b, 'M27', (c) async {
    await open(c, '江の島の水族館');
    await c.shot('M27');
  }, dark: true);
  catalogTest(b, 'M21', (c) async {
    await open(c, '雨の日の映画');
    await c.shot('M21');
  });
  // 写真を選んで端末に保存する。「端末に保存」は何も選ばずに始める
  catalogTest(b, 'M34', (c) async {
    await open(c, '江の島の水族館');
    await c.tapKey('memory.savePhotos');
    await c.shot('M34');
  });
  catalogTest(b, 'M35', (c) async {
    await open(c, '江の島の水族館');
    await c.tapKey('memory.savePhotos');
    await c.tapKey('memory.photo.0');
    await c.tapKey('memory.photo.2');
    await c.shot('M35');
  });
  catalogTest(b, 'M36', (c) async {
    await open(c, '江の島の水族館');
    await c.tapKey('memory.savePhotos');
    await c.tapKey('memory.photo.0');
    await c.tapKey('memory.photo.2');
    await c.shot('M36');
  }, dark: true);
  // 写真を足す・消すときの進み具合 (下に固定したバーと、届いていない写真の印)
  Future<CatalogUploadingStore> uploading(Cat c) async {
    late CatalogUploadingStore store;
    await c.start(
      data: catalogData(),
      photoStore: (root) => store = CatalogUploadingStore(root),
    );
    await c.tapTab('思い出');
    return store;
  }

  catalogTest(b, 'M37', (c) async {
    final store = await uploading(c);
    await c.tap(find.text('江の島の水族館'));
    store.progress.value = {
      'm1': const PhotoUploadProgress(done: 1, total: 3, sending: 0.6),
    };
    store.pending.value = {'photos/m1/2.png': 0.6, 'photos/m1/3.png': null};
    await c.tapKey('memory.savePhotos');
    await c.tapKey('memory.endSelect');
    await c.scrollToEnd();
    await c.shot('M37');
  });
  catalogTest(b, 'M38', (c) async {
    final store = await uploading(c);
    await c.tap(find.text('江の島の水族館'));
    store.progress.value = {
      'm1': const PhotoUploadProgress(done: 1, total: 3, stalled: true),
    };
    store.pending.value = {'photos/m1/2.png': null, 'photos/m1/3.png': null};
    await c.shot('M38');
  }, dark: true);
  catalogTest(b, 'M39', (c) async {
    final store = await uploading(c);
    await c.tap(find.text('江の島の水族館'));
    store.progress.value = {'m1': const PhotoUploadProgress(done: 2, total: 3)};
    await c.settle();
    store.progress.value = {'m1': const PhotoUploadProgress(done: 3, total: 3)};
    store.progress.value = const {};
    await c.shot('M39');
  });
  catalogTest(b, 'M40', (c) async {
    final store = await uploading(c);
    store.progress.value = {
      'm1': const PhotoUploadProgress(done: 1, total: 3, sending: 0.6),
    };
    await c.scrollTo(find.byKey(const Key('photoUpload.m1')), alignment: 0.5);
    await c.shot('M40');
  });
  catalogTest(b, 'M41', (c) async {
    await open(c, '江の島の水族館');
    await c.t.longPress(find.byKey(const Key('memory.photo.1')));
    await c.settle();
    await c.tapKey('memory.selected.delete');
    await c.tap(find.widgetWithText(OutlinedButton, '削除'), settleAfter: false);
    await c.t.pump(const Duration(milliseconds: 900));
    await c.shot('M41');
  });
  catalogTest(b, 'M13', (c) async {
    await open(c, '江の島の水族館');
    await c.tapKey('memory.more');
    await c.shot('M13');
  });
  catalogTest(b, 'M14', (c) async {
    await open(c, '江の島の水族館');
    await c.tapKey('memory.more');
    await c.tapKey('memory.delete');
    await c.shot('M14');
  });

  Future<void> edit(Cat c) async {
    await open(c, '江の島の水族館');
    await c.tapKey('memory.more');
    await c.tapKey('memory.edit');
  }

  catalogTest(b, 'M15', (c) async {
    await edit(c);
    await c.shot('M15');
  });
  catalogTest(b, 'M16', (c) async {
    await edit(c);
    await c.tapKey('memory.date');
    await c.shot('M16');
  });
  catalogTest(b, 'M17', (c) async {
    await edit(c);
    await c.tapKey('memory.date');
    await c.tapKeyLast('diary.month.choose');
    await c.shot('M17');
  });
  catalogTest(b, 'M18', (c) async {
    await edit(c);
    await c.tapKey('memory.place');
    await c.shot('M18');
  });
  catalogTest(b, 'M19', (c) async {
    await edit(c);
    await c.tapKey('memory.place');
    await c.tapKey('place.pick.map');
    await c.shot('M19', wait: 4);
  });
  catalogTest(b, 'M20', (c) async {
    await memories(c);
    await c.tapKey('memories.add');
    await c.shot('M20');
  });

  // ── 予定を思い出にする (写真の候補) ──
  // 11/15 の「谷中でさんぽ」(ホームの「やること」)。その日の写真を 2 枚用意する
  Future<void> fromPlan(Cat c, {bool showCandidates = false}) async {
    final lib = await c.photoLibrary([
      ('c1', DateTime(2026, 11, 15, 11)),
      ('c2', DateTime(2026, 11, 15, 14)),
    ]);
    await c.start(data: catalogData(), photoLibrary: lib);
    await c.tapKey('home.makeMemory.p0');
    if (showCandidates) await c.tapKey('memory.candidates.show');
  }

  catalogTest(b, 'M24', (c) async {
    await fromPlan(c);
    await c.shot('M24');
  });
  catalogTest(b, 'M25', (c) async {
    await fromPlan(c, showCandidates: true);
    await c.shot('M25');
  });
  catalogTest(b, 'M26', (c) async {
    await fromPlan(c, showCandidates: true);
    await c.tapKey('memory.candidate.c1');
    await c.shot('M26');
  });
  catalogTest(b, 'M33', (c) async {
    await fromPlan(c, showCandidates: true);
    await c.tapKey('memory.candidate.c1');
    await c.tapKey('memory.candidate.c2');
    await c.shot('M33');
  });
}

void main() {
  final b = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // ずっと続くキャラクターの動きは、止まるのを待つ操作 (pumpAndSettle) を終わらせないので止める
  WalkingPair.idle = false;
  registerM(b);
}
