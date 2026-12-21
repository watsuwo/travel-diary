// 起動してから主な画面を一通り通り、落ちないことを確かめる (エミュレーター・シミュレータで動かす)。
// main 向けの PR の CI (pr.yml の e2e) の Android エミュレーターで動き、Issue から実装するときは Claude も使う。
// 画面を足したら、ここも通すように育てる。
//
//   SHOT_DIR=build/smoke flutter drive -d <デバイス ID> \
//     --driver=test_driver/integration_test.dart --target=integration_test/smoke_test.dart
//
// 撮った画面は SHOT_DIR に PNG で残る。
// 画面の文字 (タブ名など) で操作するので、testApp で日本語に固定して動かす
// (CI のエミュレーターの言語は英語。英語の画面は test/ui/english_test.dart で確かめる)。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:odekake_techo/ui/app_mark.dart';
import 'package:material_ui/material_ui.dart';

import '../test/support/fakes.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // ずっと続くキャラクターの動きは、止まるのを待つ操作 (pumpAndSettle) を終わらせないので止める
  WalkingPair.idle = false;

  var surfaceConverted = false;
  Future<void> shot(WidgetTester t, String name) async {
    // Android は描画面を画像に切り替えてからでないと撮れない (1 回だけ)
    if (Platform.isAndroid && !surfaceConverted) {
      await binding.convertFlutterSurfaceToImage();
      surfaceConverted = true;
      await t.pump();
    }
    await binding.takeScreenshot(name);
  }

  Future<void> openTab(WidgetTester t, String label) async {
    await t.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('ペアリングから、行きたい場所の保存・予定・思い出までを通す', (t) async {
    final repo = MemoryAppRepository();
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await shot(t, 'smoke_01_pairing');

    await t.enterText(find.byKey(const Key('pairing.name')), 'さき');

    await t.pump();
    await t.ensureVisible(find.byKey(const Key('pairing.birthday')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pairing.birthday')));
    await t.pumpAndSettle();
    await chooseWheelDate(t);
    await t.ensureVisible(find.byKey(const Key('pairing.start')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pairing.start')));
    await t.pumpAndSettle();
    await shot(t, 'smoke_02_intro');
    await t.tap(find.byKey(const Key('intro.start')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.hero')), findsOneWidget);
    await shot(t, 'smoke_02_home');

    await openTab(t, '行きたい');
    await t.tap(find.byKey(const Key('places.add')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('save.name')), '海辺のカフェ');
    await t.pump();
    // タグは、はじめは選ばれていない
    await t.tap(find.byKey(const Key('save.tag.food')));
    await t.pump();
    await t.tap(find.byKey(const Key('save.submit')));
    await t.pumpAndSettle();
    await shot(t, 'smoke_03_places');

    await t.tap(find.text('海辺のカフェ'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('place.schedule')));
    await t.pumpAndSettle();
    await shot(t, 'smoke_04_date_pick');
    await t.tap(find.byKey(const Key('datePick.suggestion0')));
    await t.pumpAndSettle();
    expect(repo.data!.plans, hasLength(1));

    await openTab(t, 'カレンダー');
    await shot(t, 'smoke_05_calendar');

    await openTab(t, 'アルバム');
    await t.tap(find.byKey(const Key('memories.add')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('memory.title')), '水族館');
    await t.pump();
    await t.tap(find.byKey(const Key('memory.save')));
    await t.pumpAndSettle();
    expect(find.text('水族館'), findsOneWidget);
    await shot(t, 'smoke_06_memories');
  });
}
