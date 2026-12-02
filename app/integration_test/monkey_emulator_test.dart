// モンキーテスト (一時的なもの。コミットしない)。見本のデータを入れたあと、画面に見えている押せるもの・入力欄を
// 乱数で選んで、押す・打つ・戻る・スクロールする・タブを替える をくり返す。例外・はみ出し・拒まれた書き込みを記録する。
// 取り消せない操作 (解除・アカウントの削除・ログアウト) と、外のアプリを開く操作は押さない。
//
//   MONKEY_MODE (dart-define) = normal | bigtext | small
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/photo_store.dart';
import 'package:odekake_techo/domain/ids.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/state/app_controller.dart'
    show photoStoreProvider;

import '../test/support/fakes.dart' show testOverrides, testApp;
import 'firebase_emulator_test.dart' show Device, clearEmulators, newPair;

const mode = String.fromEnvironment('MONKEY_MODE', defaultValue: 'normal');
const steps = int.fromEnvironment('MONKEY_STEPS', defaultValue: 350);
const notesPath =
    '/private/tmp/claude-501/-Users-wataru-dev-travel-diary/42f77393-5a69-4404-acf1-0ed99d7b588d/scratchpad/monkey_$mode.txt';

void note(String s) {
  File(notesPath).writeAsStringSync('$s\n', mode: FileMode.append);
  // ignore: avoid_print
  print('[モンキー:$mode] $s');
}

final png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFBQIAX8jx0gAAAABJRU5ErkJggg==',
);

/// 押さないもの (取り消せない・外のアプリを開く・端末の設定を開く)。
const forbidden = [
  'ペアの解除',
  'ペアを解除',
  '解除',
  'アカウントの削除',
  'アカウントを削除',
  'ログアウト',
  'はじめからやり直す',
  '書き出す',
  '自分の投稿を書き出す',
  '設定を開く',
  '地図で見る',
  '保存元',
  'ライセンス',
  '共有',
  '招待コードを送る',
  '送る',
  'オンにする',
  'アプリロック',
];

const sampleTexts = [
  '',
  'カフェ',
  '🍣🍺 寿司',
  'とても長い文字の入力を試しています。とても長い文字の入力を試しています。とても長い文字の入力を試しています。とても長い文字の入力を試しています。',
  '<b>太字</b> & "quote" \'single\'',
  '   ',
  'ﾊﾟﾝ',
  '12345678901234567890',
  '改行\nあり',
];

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('モンキー ($mode)', (t) async {
    File(notesPath).writeAsStringSync('');
    final rnd = Random(20261202 + mode.hashCode);
    var shots = 0;
    Future<void> shot(String name) async {
      try {
        await binding.takeScreenshot(
          'm_${mode}_${(shots++).toString().padLeft(3, '0')}_$name',
        );
      } catch (_) {}
    }

    // 画面の条件
    if (mode == 'bigtext') {
      t.platformDispatcher.textScaleFactorTestValue = 1.6;
    }
    if (mode == 'huge') {
      t.platformDispatcher.textScaleFactorTestValue = 2.0;
    }
    if (mode == 'small') {
      // 画面の大きさは機種のまま (iPhone SE のシミュレーターで流す)。ダークモード
      t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    }
    addTearDown(() {
      t.platformDispatcher.clearAllTestValues();
      t.view.reset();
    });

    // 例外とはみ出しを集める (種類ごとに、はじめの 1 回だけ撮る)
    final seen = <String, int>{};
    final firstScreen = <String, String>{};
    var currentScreen = '起動';
    final oldOnError = FlutterError.onError;
    FlutterError.onError = (d) {
      final kind = d.exceptionAsString().split('\n').first;
      final key = kind.length > 160 ? kind.substring(0, 160) : kind;
      seen[key] = (seen[key] ?? 0) + 1;
      firstScreen.putIfAbsent(key, () => currentScreen);
    };
    addTearDown(() => FlutterError.onError = oldOnError);

    Future<void> wait([int ms = 300]) async {
      for (var i = 0; i < ms ~/ 100; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    // ---- 見本のデータ (相手が入れたことにする)
    await clearEmulators();
    final me = await Device.open('saki');
    final pair = newPair(me);
    await me.repo.createPair(pair);
    await me.until((d) => d.pair != null);
    final kenta = await Device.open('kenta');
    await kenta.repo.joinPair(code: pair.inviteCode, myName: 'けんた');
    await me.until((d) => d.pair?.isComplete ?? false);
    final now = DateTime.now();
    final placeIds = <String>[];
    final names = [
      '海辺のカフェ',
      '鎌倉の大仏',
      '葉山の海',
      '雑貨屋 ぽると',
      '箱根 温泉',
      '水族館',
      'パン屋',
      '美術館',
    ];
    for (var i = 0; i < names.length; i++) {
      final id = newId();
      placeIds.add(id);
      await (i.isEven ? me : kenta).repo.addPlace(
        Place(
          id: id,
          name: names[i],
          tag: PlaceTag.values[i % PlaceTag.values.length],
          addedBy: (i.isEven ? me : kenta).uid,
          createdAt: now,
          updatedAt: now,
          location: i < 5
              ? PlaceLocation(35.3 + i * 0.02, 139.5 + i * 0.02)
              : null,
          area: i < 5 ? const PlaceArea(prefecture: '神奈川県', city: '鎌倉市') : null,
        ),
      );
    }
    for (final (title, days, ids, time) in [
      ('鎌倉デート', 3, [placeIds[0], placeIds[1]], '11:00'),
      ('箱根旅行', 10, [placeIds[4]], null),
      ('昨日のランチ', -1, [placeIds[0]], '12:30'),
      ('先月の散歩', -30, [placeIds[2]], null),
    ]) {
      final d = now.add(Duration(days: days));
      await kenta.repo.addPlan(
        Plan(
          id: newId(),
          title: title,
          date: DateTime(d.year, d.month, d.day),
          startTime: time,
          createdBy: kenta.uid,
          createdAt: now,
          updatedAt: now,
          placeIds: ids,
        ),
      );
    }
    for (final (title, days) in [
      ('水族館デート', -40),
      ('1年前の旅行', -365),
      ('誕生日', -100),
    ]) {
      final d = now.add(Duration(days: days));
      await me.repo.addMemory(
        Memory(
          id: newId(),
          title: title,
          date: DateTime(d.year, d.month, d.day),
          createdBy: me.uid,
          createdAt: now,
          updatedAt: now,
          placeIds: [placeIds[5]],
        ),
      );
    }
    await me.until((d) => d.memories.length == 3 && d.plans.length == 4);

    // ---- アプリを開く
    final tmp = Directory.systemTemp.createTempSync('monkey');
    final photoRoot = Directory('${tmp.path}/docs')..createSync();
    final pick = (File('${tmp.path}/p.png')..writeAsBytesSync(png)).path;
    final overrides = testOverrides(
      repo: me.repo,
      clock: DateTime.now,
      photoRoot: photoRoot,
      pickedPhotos: [pick],
    );
    overrides[1] = photoStoreProvider.overrideWithValue(
      FirebasePhotoStore(photoRoot, me.storage),
    );
    await t.pumpWidget(testApp(overrides));
    await wait(2000);
    await shot('start');

    String describe(Element e) {
      final texts = <String>[];
      void visit(Element el) {
        final w = el.widget;
        if (w is Text && w.data != null) texts.add(w.data!);
        if (texts.length < 3) el.visitChildren(visit);
      }

      visit(e);
      final w = e.widget;
      if (w is Tooltip) texts.add('tooltip:${w.message}');
      if (w is IconButton && w.tooltip != null)
        texts.add('tooltip:${w.tooltip}');
      return '${w.runtimeType}(${texts.join('/')})';
    }

    bool allowed(Element e) {
      final d = describe(e);
      return !forbidden.any(d.contains);
    }

    /// いまの画面の名前 (AppBar の見出し、なければ選んでいるタブ)。
    String screenName() {
      final titles = find.descendant(
        of: find.byType(AppBar),
        matching: find.byType(Text),
      );
      if (titles.hitTestable().evaluate().isNotEmpty) {
        final w = titles.hitTestable().evaluate().first.widget as Text;
        return w.data ?? '?';
      }
      final nav = find.byType(NavigationBar);
      if (nav.evaluate().isNotEmpty) {
        final bar = t.widget<NavigationBar>(nav.first);
        return 'タブ${bar.selectedIndex}';
      }
      return '?';
    }

    final visited = <String>{};
    final actions = <String, int>{};
    for (var i = 0; i < steps; i++) {
      currentScreen = screenName();
      if (visited.add(currentScreen)) await shot('screen_$currentScreen');
      final roll = rnd.nextDouble();
      String action;
      try {
        if (roll < 0.08 &&
            find.byType(NavigationBar).hitTestable().evaluate().isNotEmpty) {
          final dests = find.descendant(
            of: find.byType(NavigationBar),
            matching: find.byType(NavigationDestination),
          );
          final n = dests.evaluate().length;
          await t.tap(dests.at(rnd.nextInt(n)));
          action = 'タブ';
        } else if (roll < 0.16) {
          final b = find.byType(BackButton).hitTestable();
          if (b.evaluate().isNotEmpty) {
            await t.tap(b.first);
          } else {
            await t.pageBack().catchError((_) {});
          }
          action = '戻る';
        } else if (roll < 0.24) {
          final s = find.byType(Scrollable).hitTestable();
          if (s.evaluate().isNotEmpty) {
            await t.fling(
              s.at(rnd.nextInt(s.evaluate().length)),
              Offset(0, rnd.nextBool() ? -400 : 400),
              1500,
            );
          }
          action = 'スクロール';
        } else if (roll < 0.36 &&
            find.byType(EditableText).hitTestable().evaluate().isNotEmpty) {
          final fields = find.byType(EditableText).hitTestable();
          final n = fields.evaluate().length;
          await t.enterText(
            fields.at(rnd.nextInt(n)),
            sampleTexts[rnd.nextInt(sampleTexts.length)],
          );
          action = '入力';
        } else {
          final candidates = [
            ...find
                .byWidgetPredicate(
                  (w) =>
                      (w is InkWell && w.onTap != null) ||
                      (w is ButtonStyleButton && w.onPressed != null) ||
                      (w is IconButton && w.onPressed != null) ||
                      (w is FloatingActionButton && w.onPressed != null) ||
                      (w is ListTile && w.onTap != null) ||
                      w is Checkbox ||
                      w is Switch,
                )
                .hitTestable()
                .evaluate(),
          ].where(allowed).toList();
          if (candidates.isEmpty) {
            action = '押せるものなし';
            await t.pageBack().catchError((_) {});
          } else {
            final e = candidates[rnd.nextInt(candidates.length)];
            action = '押す ${describe(e)}';
            final box = e.renderObject as RenderBox?;
            if (box != null && box.hasSize) {
              await t.tapAt(box.localToGlobal(box.size.center(Offset.zero)));
            }
          }
        }
      } catch (e) {
        action = '操作できず: ${'$e'.split('\n').first}';
      }
      actions[action.split(' ').first] =
          (actions[action.split(' ').first] ?? 0) + 1;
      await wait(rnd.nextInt(3) == 0 ? 900 : 350);
      final ex = t.takeException();
      if (ex != null) {
        final key = 'テストに上がった例外: ${'$ex'.split('\n').first}';
        if (!seen.containsKey(key)) {
          note('[$i] $currentScreen で「$action」のあと $key');
          await shot('exception_$i');
        }
        seen[key] = (seen[key] ?? 0) + 1;
      }
      if (i % 50 == 0) note('[$i] いま: $currentScreen');
    }

    // 解除・削除されていないこと (押さないはずのものを押していない)
    note('ペア: ${me.now.pair?.isUnpaired == true ? '解除された!' : '残っている'}');
    note('行った画面 (${visited.length}): ${visited.join(', ')}');
    note('操作の数: $actions');
    note(
      'データ: 場所${me.now.places.length} 予定${me.now.plans.length} 思い出${me.now.memories.length} 記念日${me.now.specialDays.length}',
    );
    note(
      '拒まれた書き込み: 自分=${me.writeErrors.map((e) => '$e'.split('\n').first).toSet()} 相手=${kenta.writeErrors.length}',
    );
    note('読み込みのエラー: ${me.streamErrors}');
    note('== 画面の例外・はみ出し (種類ごとの回数と、最初に出た画面) ==');
    for (final MapEntry(:key, :value) in seen.entries) {
      note('$value 回 [${firstScreen[key] ?? '?'}] $key');
    }
    await shot('end');
    FlutterError.onError = oldOnError;
    await kenta.close();
    await me.close();
  }, timeout: const Timeout(Duration(minutes: 25)));
}
