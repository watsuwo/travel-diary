// 行きたい場所を地図で見る・地図で位置を決める。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/place_search.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/place_row.dart';
import 'package:odekake_techo/ui/places_tab.dart';
import 'package:odekake_techo/ui/ticket.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

Place place(String id, String name, {PlaceLocation? at}) => Place(
  updatedAt: DateTime(2024, 4, 1),
  id: id,
  name: name,
  tag: PlaceTag.food,
  addedBy: 'me',
  createdAt: DateTime(2024, 4, 1),
  location: at,
);

void main() {
  testWidgets('地図に切り替えると、位置がわかる場所だけピンが立ち、押すと詳細が開く', (t) async {
    final data = seededData();
    final repo = MemoryAppRepository(
      data.copyWith(
        places: [
          place('a', '喫茶 ふたり', at: const PlaceLocation(35.66, 139.70)),
          place('b', '海辺のカフェ'),
        ],
      ),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, '行きたい');

    await t.tap(find.byKey(const Key('places.viewToggle')));
    await t.pumpAndSettle();

    expect(find.byKey(const Key('map.pin.a')), findsOneWidget);
    expect(find.byKey(const Key('map.pin.b')), findsNothing);
    expect(find.textContaining('1件はまだ地図に置かれていません'), findsOneWidget);

    await t.tap(find.byKey(const Key('map.pin.a')));
    await t.pumpAndSettle();
    expect(find.text('位置を変更'), findsOneWidget);
  });

  testWidgets('表示できるピンがなければ、絞り込みを保ったまま一覧に戻れる', (t) async {
    final repo = MemoryAppRepository(
      seededData().copyWith(places: [place('a', '鎌倉の海'), place('b', '横浜の海')]),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    await t.enterText(find.byKey(const Key('list.search')), '鎌倉');
    await t.pump();
    await t.tap(find.byKey(const Key('places.viewToggle')));
    await t.pumpAndSettle();
    expect(find.text('地図上の位置が未設定の場所が1件あります。'), findsOneWidget);
    await t.tap(find.text('一覧で見る'));
    await t.pumpAndSettle();
    expect(find.text('鎌倉の海'), findsOneWidget);
    expect(find.text('横浜の海'), findsNothing);
  });

  testWidgets('位置のない場所は、詳細から地図を押して位置を決められる', (t) async {
    final data = seededData();
    final repo = MemoryAppRepository(
      data.copyWith(places: [place('b', '海辺のカフェ')]),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    await t.tap(find.text('海辺のカフェ'));
    await t.pumpAndSettle();

    await t.tap(find.byKey(const Key('place.pickLocation')));
    await t.pumpAndSettle();
    expect(find.text('「海辺のカフェ」の位置を地図で押してください。'), findsOneWidget);
    // まだ押していないので保存できない
    expect(
      t.widget<FilledButton>(find.byKey(const Key('mapPick.save'))).onPressed,
      isNull,
    );

    await t.tap(find.byKey(const Key('map.tap')));
    await t.pump();
    await t.tap(find.byKey(const Key('mapPick.save')));
    await t.pumpAndSettle();

    expect(repo.data!.places.single.location, fakeMapTapLocation);
    // 詳細に戻り、小さな地図にピンが出る
    expect(find.byKey(const Key('map.pin.b')), findsOneWidget);
  });

  testWidgets('地図の画面で検索できる。はじめは場所の名前が入っていて、いくつか見つかれば選ぶ', (t) async {
    final queries = <String>[];
    Future<List<PlaceSearchResult>> search(String q, Locale _) async {
      queries.add(q);
      return switch (q) {
        '海辺のカフェ' => const [],
        '鎌倉駅' => const [
          (label: '鎌倉駅(神奈川県 鎌倉市)', location: PlaceLocation(35.319, 139.550)),
          (label: '鎌倉駅(東京都 葛飾区)', location: PlaceLocation(35.74, 139.86)),
        ],
        _ => const [],
      };
    }

    final repo = MemoryAppRepository(
      seededData().copyWith(places: [place('b', '海辺のカフェ')]),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo, placeSearch: search)));
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    await t.tap(find.text('海辺のカフェ'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('place.pickLocation')));
    await t.pumpAndSettle();

    // 場所の名前で探して、見つからなければそう書く
    await t.tap(find.byKey(const Key('mapPick.searchGo')));
    await t.pumpAndSettle();
    expect(queries, ['海辺のカフェ']);
    expect(find.byKey(const Key('mapPick.searchEmpty')), findsOneWidget);

    await t.enterText(find.byKey(const Key('mapPick.search')), '鎌倉駅');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    expect(find.text('鎌倉駅(東京都 葛飾区)'), findsOneWidget);
    await t.tap(find.byKey(const Key('mapPick.result.0')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('mapPick.result.0')), findsNothing);

    await t.tap(find.byKey(const Key('mapPick.save')));
    await t.pumpAndSettle();
    expect(
      repo.data!.places.single.location,
      const PlaceLocation(35.319, 139.550),
    );
  });

  testWidgets('位置を消せる', (t) async {
    final data = seededData();
    final repo = MemoryAppRepository(
      data.copyWith(
        places: [place('a', '喫茶 ふたり', at: const PlaceLocation(35.66, 139.70))],
      ),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    await t.tap(find.text('喫茶 ふたり'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('place.pickLocation')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('mapPick.clear')));
    await t.pumpAndSettle();

    expect(repo.data!.places.single.location, isNull);
    expect(find.text('地図で位置を決める'), findsOneWidget);
  });

  testWidgets('一覧の行は、頭にタグのアイコンを角丸の四角で置き (丸にしない)、タグの名前は札で出す', (t) async {
    final repo = MemoryAppRepository(
      seededData().copyWith(places: [place('a', '喫茶 ふたり')]),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    final row = find.widgetWithText(PlaceTile, '喫茶 ふたり');
    expect(
      find.descendant(of: row, matching: find.byType(CircleAvatar)),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.descendant(of: row, matching: find.byType(PlaceTagTile)),
        matching: find.byIcon(Icons.restaurant),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.descendant(of: row, matching: find.byType(PlaceTagBadge)),
        matching: find.text('ご飯'),
      ),
      findsOneWidget,
    );
    // 仕切り線だけで区切り、行全体を押せるようにする
    expect(find.ancestor(of: row, matching: find.byType(Card)), findsNothing);
    expect(
      find.descendant(of: row, matching: find.byType(TicketFace)),
      findsNothing,
    );
  });
}
