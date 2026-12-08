// タグは任意 (docs/DESIGN.md「03 保存シート: 見た目」)。タグのない場所は、一覧にタグの名前を出さず、
// 絞り込みの「タグなし」で探せる。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

Place place(String id, String name, {PlaceTag? tag}) => Place(
  id: id,
  name: name,
  tag: tag,
  addedBy: 'me',
  createdAt: DateTime(2024, 4, 1),
  updatedAt: DateTime(2024, 4, 1),
  area: const PlaceArea(prefecture: '神奈川県', city: '鎌倉市'),
);

void main() {
  testWidgets('タグのない場所は、一覧に地域だけを出す。「タグなし」で絞り込める', (t) async {
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: MemoryAppRepository(
            seededData(withPartner: true).copyWith(
              places: [
                place('a', '海辺のカフェ', tag: PlaceTag.food),
                place('b', '名前だけの場所'),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    // タグと地域は「・」でつながず、別々に出す。タグがなければ地域だけ
    expect(find.text('ご飯'), findsOneWidget);
    expect(find.text('神奈川県 鎌倉市'), findsNWidgets(2));
    expect(find.text('神奈川県 鎌倉市・ご飯'), findsNothing);

    await t.tap(find.byKey(const Key('places.filters')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('sheet.tag.none')));
    await t.pumpAndSettle();
    expect(find.text('1件を見る'), findsOneWidget);
    await t.tap(find.byKey(const Key('sheet.apply')));
    await t.pumpAndSettle();
    expect(find.text('名前だけの場所'), findsOneWidget);
    expect(find.text('海辺のカフェ'), findsNothing);
    // かけている条件の札に「タグなし」が出る
    expect(find.widgetWithText(InputChip, 'タグなし'), findsOneWidget);
  });
}
