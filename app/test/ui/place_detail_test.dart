// 05 場所詳細の中身 (docs/DESIGN.md「05 場所詳細: 並び」): 位置がなければ案内を出し、保存元のページと、
// ここでの思い出を並べる。思い出を押すと、その思い出を開く。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/memory_detail_screen.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

void main() {
  Future<void> open(WidgetTester t, AppData data) async {
    await t.pumpWidget(testApp(testOverrides(repo: MemoryAppRepository(data))));
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    await t.tap(find.byKey(const Key('places.filter.visited')));
    await t.pumpAndSettle();
    await t.tap(find.text('海辺のカフェ'));
    await t.pumpAndSettle();
  }

  final cafe = Place(
    updatedAt: DateTime(2024, 4, 2),
    id: 'cafe',
    name: '海辺のカフェ',
    tag: PlaceTag.food,
    addedBy: 'you',
    createdAt: DateTime(2024, 4, 2),
    url: 'https://www.tabelog.com/kanagawa/A1404/123/',
  );
  AppData data() => seededData(withPartner: true).copyWith(
    places: [cafe],
    memories: [
      Memory(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'm1',
        title: '海辺でランチ',
        date: DateTime(2024, 3, 10),
        createdBy: 'me',
        placeIds: ['cafe'],
      ),
      Memory(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'm2',
        title: 'また海辺',
        date: DateTime(2024, 4, 20),
        createdBy: 'you',
        placeIds: ['cafe', 'other'],
      ),
    ],
  );

  testWidgets('位置がなければ案内を出し、保存元とここでの思い出を新しい順に並べる', (t) async {
    await open(t, data());
    expect(find.byKey(const Key('place.name')), findsOneWidget);
    expect(find.byKey(const Key('place.noLocation')), findsOneWidget);
    expect(find.text('地図で位置を決める'), findsOneWidget);
    expect(find.text('2回行った'), findsOneWidget);

    await t.scrollUntilVisible(
      find.byKey(const Key('place.memory.m1')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    // 保存元はサイトの名前 (www. を除いた host) で出す
    expect(find.text('tabelog.com'), findsOneWidget);
    expect(find.text('ここでの思い出'), findsOneWidget);
    expect(
      t.getTopLeft(find.byKey(const Key('place.memory.m2'))).dy,
      lessThan(t.getTopLeft(find.byKey(const Key('place.memory.m1'))).dy),
    );

    await t.tap(find.byKey(const Key('place.memory.m1')));
    await t.pumpAndSettle();
    expect(find.byType(MemoryDetailScreen), findsOneWidget);
  });

  testWidgets('思い出も保存元もなければ、その欄は出さない', (t) async {
    final d = data();
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: MemoryAppRepository(
            d.copyWith(
              places: [cafe.copyWith(url: '')],
              memories: const [],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    await t.tap(find.text('海辺のカフェ'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('place.source')), findsNothing);
    expect(find.text('ここでの思い出'), findsNothing);
    expect(find.byKey(const Key('place.visited')), findsNothing);
    expect(find.byKey(const Key('place.schedule')), findsOneWidget);
  });
}
