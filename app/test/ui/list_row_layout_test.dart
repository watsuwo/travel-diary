// 補足の行 (地域・タグ・状態) が 1 つもない行は、空の行を残さず、名前だけの 1 行にする
// (空の行があると、名前が上に寄って、アイコンの高さの真ん中に来ない)。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/places_tab.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

Place _place(String id, String name, {PlaceTag? tag, PlaceArea? area}) => Place(
  id: id,
  name: name,
  tag: tag,
  addedBy: 'me',
  createdAt: DateTime(2024, 4, 1),
  updatedAt: DateTime(2024, 4, 1),
  area: area,
);

void main() {
  final places = [
    _place('bare', 'なむ'),
    _place('tagged', 'カフェ', tag: PlaceTag.food),
  ];

  Future<void> pump(WidgetTester t) async {
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: MemoryAppRepository(seededData().copyWith(places: places)),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('行きたい一覧: 地域もタグも状態も保存した人もない場所は、名前だけの 1 行にする', (t) async {
    await pump(t);
    await openTab(t, '行きたい');
    ListTile tile(String name) => t.widget<ListTile>(
      find.descendant(
        of: find.widgetWithText(PlaceTile, name),
        matching: find.byType(ListTile),
      ),
    );
    expect(tile('なむ').subtitle, isNull);
    // タグがあれば、いつもどおり補足の行を出す
    expect(tile('カフェ').subtitle, isNotNull);
  });

  testWidgets('場所を選ぶ一覧: 補足がない場所は、名前だけを出す (空の行を残さない)', (t) async {
    await pump(t);
    await openTab(t, 'カレンダー');
    await t.tap(find.byType(FloatingActionButton));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('plan.place')));
    await t.pumpAndSettle();
    Finder texts(String id) => find.descendant(
      of: find.byKey(Key('place.pick.$id')),
      matching: find.byType(Text),
    );
    expect(texts('bare'), findsOneWidget);
    expect(texts('tagged'), findsNWidgets(2));
  });
}
