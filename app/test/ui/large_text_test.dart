// 文字を大きくしたとき (端末の設定で 2 倍)、読めなくなる・切れる表示がないこと。
// 撮って確かめた崩れ (2026-12-03、app/build/gallery-a11y-200) を、ここで繰り返さないようにする。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/place_row.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

AppData data() => seededData(withPartner: true).copyWith(
  places: [
    Place(
      id: 'hakone',
      name: '箱根の温泉宿',
      tag: PlaceTag.trip,
      addedBy: 'you',
      area: const PlaceArea(prefecture: '神奈川県', city: '足柄下郡箱根町'),
      createdAt: DateTime(2024, 4, 1),
      updatedAt: DateTime(2024, 4, 1),
    ),
  ],
  plans: [
    Plan(
      id: 'p1',
      title: '箱根',
      date: DateTime(2024, 5, 18),
      createdBy: 'me',
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      placeIds: const ['hakone'],
    ),
  ],
);

Future<void> pumpLarge(WidgetTester t) async {
  t.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await t.pumpWidget(testApp(testOverrides(repo: MemoryAppRepository(data()))));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('下のタブのラベルは 1 行のまま (「カレンダ / ー」と折れない)', (t) async {
    await pumpLarge(t);
    final bar = find.byType(NavigationBar);
    final home = t.getSize(
      find.descendant(of: bar, matching: find.text('ホーム')),
    );
    final calendar = t.getSize(
      find.descendant(of: bar, matching: find.text('カレンダー')),
    );
    expect(calendar.height, home.height);
    expect(t.takeException(), isNull);
  });

  testWidgets('行きたいの切り替えは 3 つとも画面の中に見え、並べ替えは次の行に回る', (t) async {
    await pumpLarge(t);
    await openTab(t, '行きたい');
    final width = t.view.physicalSize.width / t.view.devicePixelRatio;
    for (final key in [
      'places.filter.todo',
      'places.filter.visited',
      'places.filter.all',
    ]) {
      expect(t.getRect(find.byKey(Key(key))).right, lessThanOrEqualTo(width));
    }
    expect(
      t.getTopLeft(find.byKey(const Key('places.sort'))).dy,
      greaterThanOrEqualTo(
        t.getBottomLeft(find.byKey(const Key('places.filter.todo'))).dy,
      ),
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('場所の行の補足 (行く予定の日など) は、切らずに折り返す', (t) async {
    await pumpLarge(t);
    await openTab(t, '行きたい');
    final status = find.descendant(
      of: find.byType(PlaceRow),
      matching: find.textContaining('に行く予定'),
    );
    expect(t.widget<Text>(status).maxLines, greaterThan(1));
  });
}
