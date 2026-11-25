// 起動してから主な画面を一通り通り、落ちないことを確かめる (エミュレーター・シミュレータで動かす)。
// main 向けの PR の CI (pr.yml の e2e) の Android エミュレーターで動き、Issue から実装するときは Claude も使う。
// 画面を足したら、ここも通すように育てる。
//
//   SHOT_DIR=build/smoke flutter drive -d <デバイス ID> \
//     --driver=test_driver/integration_test.dart --target=integration_test/smoke_test.dart
//
// 撮った画面は SHOT_DIR に PNG で残る。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:odekake_techo/main.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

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

  testWidgets('起動して下部タブを一巡する', (t) async {
    await t.pumpWidget(const OdekakeApp());
    await t.pumpAndSettle();
    expect(find.text('ホーム（準備中）'), findsOneWidget);
    await shot(t, 'smoke_01_home');

    var n = 2;
    for (final label in ['カレンダー', '行きたい', '思い出']) {
      await t.tap(find.text(label).last);
      await t.pumpAndSettle();
      expect(find.text('$label（準備中）'), findsOneWidget);
      await shot(t, 'smoke_0${n++}_$label');
    }
  });
}
