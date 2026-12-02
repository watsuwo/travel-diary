// 探索のテスト (一時的なもの。コミットしない): 本物の画面を Firebase Local Emulator Suite につなぎ、
// 自分 (さき) が画面で、相手 (けんた) が裏で SDK から、行きたい場所・予定・思い出を何度も足したり消したりする。
// 落ちずに通ることより、気になる点 (時間がかかる・ずれる・消えない・二重になる) をログに出すことが目的。
//
//   cd firebase && firebase emulators:start ... (npm run emulators) を起動しておき、
//   cd app && flutter test integration_test/explore_emulator_test.dart -d <ID> \
//     --dart-define=USE_FIREBASE=true --dart-define=USE_FIREBASE_EMULATOR=true
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/photo_store.dart';
import 'package:odekake_techo/domain/ids.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/state/app_controller.dart'
    show photoStoreProvider;

import '../test/support/fakes.dart'
    show testOverrides, testApp, chooseWheelDate;
import 'firebase_emulator_test.dart' show Device, clearEmulators;

final notes = <String>[];
void note(String s) {
  notes.add(s);
  File(
    '/private/tmp/claude-501/-Users-wataru-dev-travel-diary/42f77393-5a69-4404-acf1-0ed99d7b588d/scratchpad/notes.txt',
  ).writeAsStringSync('$s\n', mode: FileMode.append);
  // ignore: avoid_print
  print('[探索] $s');
}

/// 1x1 の PNG。
final png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFBQIAX8jx0gAAAABJRU5ErkJggg==',
);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var shots = 0;
  Future<void> shot(WidgetTester t, String name) async {
    try {
      await binding.takeScreenshot(
        'explore_${(shots++).toString().padLeft(2, '0')}_$name',
      );
    } catch (e) {
      note('撮影に失敗 $name: $e');
    }
  }

  /// 画面を [d] だけ進める (pumpAndSettle は、読み込み中の輪が回ると終わらないので使わない場面がある)。
  Future<void> settle(WidgetTester t, [int ms = 600]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  /// [finder] が見えるまで進める。見えなければ false。かかった時間をログに出す。
  Future<bool> waitFor(
    WidgetTester t,
    Finder finder, {
    String? what,
    int seconds = 10,
    bool gone = false,
  }) async {
    final sw = Stopwatch()..start();
    while (sw.elapsed.inSeconds < seconds) {
      await t.pump(const Duration(milliseconds: 100));
      final found = finder.evaluate().isNotEmpty;
      if (found != gone) {
        if (sw.elapsedMilliseconds > 1500) {
          note('遅い: ${what ?? finder} に ${sw.elapsedMilliseconds}ms');
        }
        return true;
      }
    }
    note('待っても${gone ? '消えなかった' : '出なかった'}: ${what ?? finder}');
    return false;
  }

  /// 画面の真ん中をドラッグして、[finder] が押せるところに出るまでスクロールする (下へ、だめなら上へ)。
  Future<bool> scrollTo(WidgetTester t, Finder finder) async {
    for (final dy in [-300.0, 300.0]) {
      for (var i = 0; i < 25; i++) {
        if (finder.hitTestable().evaluate().isNotEmpty) return true;
        final size = t.view.physicalSize / t.view.devicePixelRatio;
        await t.dragFrom(
          Offset(size.width / 2, size.height * 0.55),
          Offset(0, dy),
        );
        await settle(t, 400);
      }
    }
    note('スクロールしても見つからない: $finder');
    return false;
  }

  Future<void> openTab(WidgetTester t, String label) async {
    await t.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      ),
    );
    await settle(t, 800);
  }

  Future<void> back(WidgetTester t) async {
    final nav = find.byType(BackButton);
    if (nav.evaluate().isNotEmpty) {
      await t.tap(nav.first);
    } else {
      await t.pageBack();
    }
    await settle(t, 800);
  }

  Future<void> confirmDeleteDialog(WidgetTester t) async {
    await t.tap(find.widgetWithText(FilledButton, '削除'));
    await settle(t, 800);
  }

  void checkException(WidgetTester t, String where) {
    final e = t.takeException();
    if (e != null) note('例外 ($where): $e');
  }

  setUp(clearEmulators);

  testWidgets('ふたりで行きたい場所・予定・思い出を何度も足したり消したりする', (t) async {
    final errorsSeen = <String>[];
    final oldOnError = FlutterError.onError!;
    FlutterError.onError = (d) {
      errorsSeen.add(d.exceptionAsString().split('\n').first);
      note(
        'FlutterError: ${d.exceptionAsString().split('\n').first}\n${d.stack.toString().split('\n').take(14).join('\n')}',
      );
      oldOnError(d);
    };
    addTearDown(() => FlutterError.onError = oldOnError);

    final me = await Device.open('saki');
    final tmp = Directory.systemTemp.createTempSync('explore');
    final photoRoot = Directory('${tmp.path}/docs')..createSync();
    final picks = <String>[];
    for (var i = 0; i < 4; i++) {
      final f = File('${tmp.path}/pick$i.png')..writeAsBytesSync(png);
      picks.add(f.path);
    }
    final nextPick = <String>[];
    final overrides = testOverrides(
      repo: me.repo,
      clock: DateTime.now,
      photoRoot: photoRoot,
      pickedPhotos: nextPick,
    );
    // 写真は本物の Storage (エミュレーター) に上げる (testOverrides の 2 つ目が photoStoreProvider)
    overrides[1] = photoStoreProvider.overrideWithValue(
      FirebasePhotoStore(photoRoot, me.storage),
    );
    await t.pumpWidget(testApp(overrides));
    await settle(t, 1500);
    checkException(t, '起動');
    await shot(t, 'pairing');

    // ---- 1. ペアを作る (画面)、相手が招待コードで加わる (SDK)
    final sw = Stopwatch()..start();
    await t.enterText(find.byKey(const Key('pairing.name')), 'さき');
    await t.pump();
    await t.ensureVisible(find.byKey(const Key('pairing.birthday')));
    await settle(t);
    await t.tap(find.byKey(const Key('pairing.birthday')));
    await settle(t);
    await chooseWheelDate(t);
    await t.ensureVisible(find.byKey(const Key('pairing.start')));
    await settle(t);
    await t.tap(find.byKey(const Key('pairing.start')));
    await waitFor(
      t,
      find.byKey(const Key('intro.start')),
      what: 'ペア作成後の使い方の画面',
    );
    note('ペア作成→使い方の画面まで ${sw.elapsedMilliseconds}ms');
    await shot(t, 'intro');
    await t.tap(find.byKey(const Key('intro.start')));
    await settle(t, 1200);
    await shot(t, 'home_alone');
    final code = me.now.pair!.inviteCode;
    final kenta = await Device.open('kenta');
    sw.reset();
    await kenta.repo.joinPair(code: code, myName: 'けんた');
    await kenta.until((d) => d.pair?.isComplete ?? false);
    await me.until((d) => d.pair?.isComplete ?? false);
    note('相手の参加が自分のデータに届くまで ${sw.elapsedMilliseconds}ms');
    await waitFor(
      t,
      find.byKey(const Key('home.inviteCode')),
      what: '招待コードの表示が消える',
      gone: true,
    );
    await settle(t, 1000);
    await shot(t, 'home_paired');
    checkException(t, 'ペア');

    // ---- 2. 行きたい場所を画面で 12 件足す (いろいろな名前・タグ・URL)
    await openTab(t, '行きたい');
    final names = <String>[
      '海辺のカフェ',
      '🍣 寿司 すきやばし 本店',
      'とても長い名前のお店です。銀座の路地裏にある隠れ家的なイタリアンレストラン「トラットリア・ダ・ジョルジョ」',
      '  前後に空白  ',
      '海辺のカフェ', // 同じ名前 (重複の確認が出るはず)
      'Blue Bottle Coffee 清澄白河',
      '<script>alert(1)</script>',
      '箱根 温泉',
      '水族館',
      '動物園',
      '美術館',
      'パン屋',
    ];
    final tags = ['food', 'shop', 'nature'];
    for (var i = 0; i < names.length; i++) {
      sw.reset();
      await t.tap(find.byKey(const Key('places.add')));
      await settle(t);
      await t.enterText(find.byKey(const Key('save.name')), names[i]);
      await t.pump();
      final tag = find.byKey(Key('save.tag.${tags[i % 3]}'));
      if (tag.evaluate().isNotEmpty) {
        await t.tap(tag);
        await t.pump();
      }
      if (i == 5) {
        await t.enterText(
          find.byKey(const Key('save.url')),
          'https://maps.app.goo.gl/xxxxxxxx',
        );
        await settle(t, 1500);
      }
      await t.ensureVisible(find.byKey(const Key('save.submit')));
      await t.tap(find.byKey(const Key('save.submit')));
      await settle(t);
      if (find.byKey(const Key('save.duplicate.save')).evaluate().isNotEmpty) {
        note('重複の確認が出た: ${names[i]}');
        await shot(t, 'duplicate');
        await t.tap(find.byKey(const Key('save.duplicate.save')));
        await settle(t);
      } else if (i == 4) {
        note('同じ名前「${names[i]}」でも重複の確認が出なかった');
      }
      if (find.byKey(const Key('save.submit')).evaluate().isNotEmpty) {
        note('保存のシートが閉じない: ${names[i]}');
        await shot(t, 'save_stuck_$i');
        await t.tap(find.byKey(const Key('save.close')));
        await settle(t);
        if (find.byKey(const Key('discard.confirm')).evaluate().isNotEmpty) {
          await t.tap(find.byKey(const Key('discard.confirm')));
          await settle(t);
        }
      }
      checkException(t, '場所の保存 $i');
    }
    await me.until((d) => d.places.length >= names.length - 1);
    note('自分のデータの場所の数: ${me.now.places.length}');
    for (final p in me.now.places) {
      if (p.name != p.name.trim()) note('前後の空白が残った名前: "${p.name}"');
    }
    await kenta.until((d) => d.places.length == me.now.places.length);
    note('相手にも ${kenta.now.places.length} 件届いた');
    await shot(t, 'places_12');

    // ---- 3. 相手が 10 件足す (自分は一覧を見たまま)
    sw.reset();
    final kentaIds = <String>[];
    for (var i = 0; i < 10; i++) {
      final id = newId();
      kentaIds.add(id);
      await kenta.repo.addPlace(
        Place(
          id: id,
          name: 'けんたの場所$i',
          tag: PlaceTag.values[i % PlaceTag.values.length],
          addedBy: kenta.uid,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          area: i.isEven
              ? const PlaceArea(prefecture: '神奈川県', city: '鎌倉市')
              : const PlaceArea(prefecture: '東京都', city: '渋谷区'),
        ),
      );
    }
    await me.until((d) => d.places.length >= names.length - 1 + 10);
    note('相手の 10 件が自分のデータに届くまで ${sw.elapsedMilliseconds}ms');
    await settle(t, 1000);
    await shot(t, 'places_with_partner');
    // 一覧の上から順に何が出ているか
    final listed = find.textContaining('けんたの場所').evaluate().length;
    note('一覧に見えている相手の場所の数 (画面内): $listed');
    checkException(t, '相手の場所');

    // ---- 4. 場所を開いて削除 (画面)
    for (final name in ['パン屋', '動物園', '水族館']) {
      final target = find.text(name);
      await scrollTo(t, target);
      await t.tap(target.hitTestable().first);
      await settle(t);
      await t.tap(find.byTooltip('削除'));
      await settle(t);
      await shot(t, 'delete_place_$name');
      await confirmDeleteDialog(t);
      await waitFor(
        t,
        find.text(name),
        what: '削除した「$name」が一覧から消える',
        gone: true,
      );
      checkException(t, '場所の削除 $name');
    }
    await kenta.until((d) => !d.places.any((p) => p.name == '水族館'));

    // ---- 5. 自分が開いているあいだに、相手が消す
    final victim = me.now.places.firstWhere((p) => p.name == '美術館');
    await scrollTo(t, find.text('美術館'));
    await t.tap(find.text('美術館').hitTestable().first);
    await settle(t);
    await kenta.repo.deletePlace(victim.id);
    await waitFor(t, find.text('この場所は削除されました'), what: '開いている場所が相手に消された表示');
    await shot(t, 'place_deleted_by_partner');
    await back(t);
    checkException(t, '相手が消す');

    // ---- 6. 予定: 場所から「この日行く」で予定にする (何件も)
    var planCount = me.now.plans.length;
    for (final name in ['海辺のカフェ', '箱根 温泉', 'Blue Bottle Coffee 清澄白河']) {
      final target = find.text(name);
      await scrollTo(t, target);
      await t.tap(target.hitTestable().first);
      await settle(t);
      final schedule = find.byKey(const Key('place.schedule'));
      if (schedule.evaluate().isEmpty) {
        note('「$name」に予定にするボタンがない');
        await back(t);
        continue;
      }
      await t.ensureVisible(schedule);
      await t.tap(schedule);
      await settle(t, 1000);
      await shot(t, 'date_pick_$name');
      final sug = find.byKey(const Key('datePick.suggestion0'));
      if (sug.evaluate().isEmpty) {
        note('「$name」の日付の候補が出ない');
        await back(t);
        await back(t);
        continue;
      }
      await t.tap(sug);
      await settle(t, 1200);
      planCount++;
      checkException(t, '予定 $name');
      // 場所の画面に戻っているか
      if (find.byType(BackButton).evaluate().isNotEmpty) await back(t);
    }
    await me.until((d) => d.plans.length == planCount);
    final days = me.now.plans.map((p) => ymd(p.date)).toList();
    note('予定の日付: $days');
    if (days.toSet().length != days.length) note('同じ日に予定が重なって提案された: $days');

    // 相手も予定を 5 件足す (今日から 1〜5 日後)
    for (var i = 1; i <= 5; i++) {
      await kenta.repo.addPlan(
        Plan(
          id: newId(),
          title: 'けんたの予定$i',
          date: DateTime.now().add(Duration(days: i)),
          createdBy: kenta.uid,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
    }
    await me.until((d) => d.plans.length == planCount + 5);
    await openTab(t, 'カレンダー');
    await settle(t, 1000);
    await shot(t, 'calendar');
    await openTab(t, 'ホーム');
    await settle(t, 1000);
    await shot(t, 'home_with_plans');

    // カレンダーで予定を消す
    await openTab(t, 'カレンダー');
    final plan1 = me.now.plans.firstWhere((p) => p.title == 'けんたの予定1');
    final planTile = find.byKey(Key('calendar.plan.${plan1.id}'));
    if (planTile.evaluate().isEmpty) {
      // その日を選ぶ
      final day = find.byKey(
        Key('calendar.day.${plan1.date.month}-${plan1.date.day}'),
      );
      if (day.evaluate().isNotEmpty) {
        await t.tap(day.first);
        await settle(t);
      }
    }
    if (planTile.evaluate().isNotEmpty) {
      await t.ensureVisible(planTile);
      await settle(t);
      final del = find.descendant(of: planTile, matching: find.byTooltip('削除'));
      if (del.evaluate().isNotEmpty) {
        await t.tap(del);
      } else {
        await t.tap(planTile);
        await settle(t);
        await shot(t, 'plan_opened');
        final del2 = find.byTooltip('削除');
        if (del2.evaluate().isNotEmpty) await t.tap(del2.first);
      }
      await settle(t);
      if (find.widgetWithText(FilledButton, '削除').evaluate().isNotEmpty) {
        await confirmDeleteDialog(t);
        await kenta.until((d) => !d.plans.any((p) => p.id == plan1.id));
        note('カレンダーから予定を消せた');
      } else {
        note('カレンダーで予定の削除ボタンが見つからない');
        await shot(t, 'plan_no_delete');
      }
      if (find.byType(BackButton).evaluate().isNotEmpty) await back(t);
    } else {
      note('カレンダーに「けんたの予定1」が見つからない');
    }
    checkException(t, 'カレンダー');

    // 予定に入れた場所を消すと、予定はどうなるか
    final plannedPlace = me.now.places.firstWhere((p) => p.name == '箱根 温泉');
    await kenta.repo.deletePlace(plannedPlace.id);
    await me.until((d) => !d.places.any((p) => p.id == plannedPlace.id));
    final orphan = me.now.plans.where(
      (p) => p.placeIds.contains(plannedPlace.id),
    );
    note('消した場所を指したままの予定: ${orphan.map((p) => p.title).toList()}');
    await openTab(t, 'ホーム');
    await settle(t, 800);
    await shot(t, 'home_after_place_deleted');
    checkException(t, '予定の場所を消す');

    // ---- 7. 思い出: 画面で写真つきで 4 件、写真なしで 2 件
    await openTab(t, '思い出');
    for (var i = 0; i < 6; i++) {
      sw.reset();
      nextPick
        ..clear()
        ..addAll(i < 4 ? picks.take(i + 1) : const <String>[]);
      await t.tap(find.byKey(const Key('memories.add')));
      await settle(t);
      await t.enterText(find.byKey(const Key('memory.title')), '思い出$i');
      await t.pump();
      if (nextPick.isNotEmpty) {
        final add = find.byKey(const Key('memory.addPhotos'));
        await t.ensureVisible(add);
        await settle(t);
        await t.tap(add);
        await settle(t);
      }
      await t.ensureVisible(find.byKey(const Key('memory.save')));
      await t.tap(find.byKey(const Key('memory.save')));
      await waitFor(
        t,
        find.byKey(const Key('memory.save')),
        what: '思い出$i の保存 (写真 ${nextPick.length} 枚) で画面が閉じる',
        gone: true,
        seconds: 20,
      );
      note('思い出$i の保存 (写真 ${nextPick.length} 枚): ${sw.elapsedMilliseconds}ms');
      checkException(t, '思い出 $i');
    }
    await kenta.until((d) => d.memories.length == 6);
    final photosTotal = me.now.memories.fold<int>(
      0,
      (s, m) => s + m.photos.length,
    );
    note('思い出 6 件・写真 $photosTotal 枚 (期待 10)');
    await settle(t, 1500);
    await shot(t, 'memories');

    // Storage に本当に上がったか
    final storageList = await me.storage
        .ref('pairs/${me.now.pair!.id}')
        .listAll()
        .then((r) => r.prefixes.length + r.items.length)
        .catchError((Object e) {
          note('Storage の一覧に失敗: $e');
          return -1;
        });
    note('Storage の pairs/<id> の下: $storageList');

    // 思い出を画面で消す (2 件)
    for (final title in ['思い出0', '思い出5']) {
      final target = find.text(title);
      await scrollTo(t, target);
      await t.tap(target.hitTestable().first);
      await settle(t, 1000);
      await t.tap(find.byTooltip('削除'));
      await settle(t);
      await confirmDeleteDialog(t);
      await waitFor(t, find.text(title), what: '思い出「$title」が消える', gone: true);
      checkException(t, '思い出の削除 $title');
    }
    await kenta.until((d) => d.memories.length == 4);

    // 相手が、自分の開いている思い出を消す
    final m3 = me.now.memories.firstWhere((m) => m.title == '思い出3');
    await scrollTo(t, find.text('思い出3'));
    await t.tap(find.text('思い出3').hitTestable().first);
    await settle(t, 1000);
    await shot(t, 'memory_detail_4photos');
    await kenta.repo.deleteMemory(m3.id);
    await waitFor(t, find.text('この思い出は削除されました'), what: '相手が消した思い出の表示');
    await back(t);
    checkException(t, '相手が思い出を消す');

    // ---- 8. 足してすぐ消すを素早く繰り返す (画面と相手の両方)
    sw.reset();
    for (var i = 0; i < 8; i++) {
      final id = newId();
      final p = Place(
        id: id,
        name: 'すぐ消す$i',
        tag: PlaceTag.food,
        addedBy: me.uid,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await me.repo.addPlace(p);
      if (i.isEven) {
        // 相手は、届いて見えてから消す
        await kenta.until((d) => d.places.any((x) => x.id == id));
        await kenta.repo.deletePlace(id);
      } else {
        await me.repo.deletePlace(id);
      }
    }
    await settle(t, 2000);
    await me.until((d) => !d.places.any((p) => p.name.startsWith('すぐ消す')));
    await kenta.until((d) => !d.places.any((p) => p.name.startsWith('すぐ消す')));
    note('足してすぐ消す × 8 が両方で落ち着くまで ${sw.elapsedMilliseconds}ms');

    // 同じ場所を、ふたりが同時に書き換える
    final shared = me.now.places.firstWhere((p) => p.name == '海辺のカフェ');
    await Future.wait([
      me.repo.updatePlace(shared.copyWith(name: '海辺のカフェ (さき)')),
      kenta.repo.updatePlace(shared.copyWith(name: '海辺のカフェ (けんた)')),
    ]);
    await settle(t, 2000);
    final after = me.now.places.firstWhere((p) => p.id == shared.id);
    final afterK = kenta.now.places.firstWhere((p) => p.id == shared.id);
    note('同時に書き換えた結果: 自分=${after.name} 相手=${afterK.name}');

    // ---- 9. 数を増やす: 相手が 60 件の場所を一度に足す
    sw.reset();
    await Future.wait([
      for (var i = 0; i < 60; i++)
        kenta.repo.addPlace(
          Place(
            id: newId(),
            name: 'まとめて$i',
            tag: PlaceTag.values[i % PlaceTag.values.length],
            addedBy: kenta.uid,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
            area: [
              const PlaceArea(prefecture: '東京都', city: '渋谷区'),
              const PlaceArea(prefecture: '東京都', city: '台東区'),
              const PlaceArea(prefecture: '神奈川県', city: '横浜市'),
              null,
            ][i % 4],
          ),
        ),
    ]);
    await me.until(
      (d) => d.places.where((p) => p.name.startsWith('まとめて')).length == 60,
    );
    note('相手の 60 件が届くまで ${sw.elapsedMilliseconds}ms');
    await openTab(t, '行きたい');
    await settle(t, 1500);
    await shot(t, 'places_many');
    final fs = Stopwatch()..start();
    await t.fling(find.byType(Scrollable).last, const Offset(0, -3000), 3000);
    await settle(t, 1500);
    note('長い一覧のフリング: ${fs.elapsedMilliseconds}ms');
    await shot(t, 'places_many_scrolled');
    await openTab(t, 'ホーム');
    await settle(t, 1500);
    await shot(t, 'home_many');
    checkException(t, '大量');

    // ---- 9b. 探す・絞り込む・並べ替える (画面)
    await openTab(t, '行きたい');
    await t.enterText(find.byKey(const Key('list.search')), 'まとめて1');
    await settle(t, 800);
    await shot(t, 'search_text');
    await t.tap(find.byKey(const Key('list.filterClear')));
    await settle(t, 800);
    await t.tap(find.byKey(const Key('places.tags')));
    await settle(t, 800);
    await t.tap(find.widgetWithText(CheckboxListTile, 'お店'));
    await t.pump();
    await t.tap(find.widgetWithText(CheckboxListTile, '観光'));
    await settle(t, 400);
    await shot(t, 'sheet_tags');
    await t.tap(find.byKey(const Key('sheet.apply')));
    await settle(t, 800);
    await t.ensureVisible(find.byKey(const Key('places.areas')));
    await settle(t, 400);
    await t.tap(find.byKey(const Key('places.areas')));
    await settle(t, 800);
    await shot(t, 'sheet_areas');
    await t.tap(find.widgetWithText(CheckboxListTile, '東京都すべて'));
    await settle(t, 400);
    await shot(t, 'sheet_areas_tokyo');
    await t.tap(find.byKey(const Key('sheet.apply')));
    await settle(t, 800);
    await shot(t, 'places_filtered');
    await t.ensureVisible(find.byKey(const Key('places.sort')));
    await settle(t, 400);
    await t.tap(find.byKey(const Key('places.sort')));
    await settle(t, 800);
    await shot(t, 'sheet_sort');
    await t.tap(find.text('古く保存した順'));
    await settle(t, 800);
    await shot(t, 'places_filtered_oldest');
    await t.tap(find.byKey(const Key('list.filterClear')));
    await settle(t, 800);
    await openTab(t, '思い出');
    await t.enterText(find.byKey(const Key('list.search')), '思い出2');
    await settle(t, 800);
    await shot(t, 'memories_search');
    await t.enterText(find.byKey(const Key('list.search')), 'ない思い出');
    await settle(t, 800);
    await shot(t, 'memories_nomatch');
    await t.tap(find.byKey(const Key('list.filterClear')));
    await settle(t, 800);
    checkException(t, '探す・絞り込む');

    // まとめて消す
    sw.reset();
    final bulk = me.now.places.where((p) => p.name.startsWith('まとめて')).toList();
    await Future.wait([for (final p in bulk) kenta.repo.deletePlace(p.id)]);
    await me.until((d) => !d.places.any((p) => p.name.startsWith('まとめて')));
    note('60 件を消して届くまで ${sw.elapsedMilliseconds}ms');

    // ---- 10. 書き込みのエラー・ストリームのエラー
    note('自分の拒まれた書き込み: ${me.writeErrors}');
    note('相手の拒まれた書き込み: ${kenta.writeErrors}');
    note('自分の読み込みのエラー: ${me.streamErrors}');
    note('FlutterError の数: ${errorsSeen.length}');
    await shot(t, 'end');

    FlutterError.onError = oldOnError;
    // ignore: avoid_print
    print('===== 探索のまとめ =====\n${notes.join('\n')}');
    await kenta.close();
    await me.close();
  }, timeout: const Timeout(Duration(minutes: 15)));
}
