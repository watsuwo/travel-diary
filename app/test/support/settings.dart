// 設定の画面を開いて、行を押すテストの道具。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/flow_test.dart' show openTab;

Future<void> openSettings(WidgetTester t) async {
  await openTab(t, '設定');
  await t.pumpAndSettle();
}

Future<void> tapTile(WidgetTester t, String key) async {
  final tile = find.byKey(Key(key));
  await t.ensureVisible(tile);
  await t.pumpAndSettle();
  await t.tap(tile);
  await t.pumpAndSettle();
}
