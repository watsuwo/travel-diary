// 予定の詳細と地図のアプリ (docs/DESIGN.md「07 予定の詳細と地図アプリ」)。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/map_links.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/place_detail_screen.dart';
import 'package:odekake_techo/ui/plan_detail_screen.dart';

import '../support/fakes.dart';

const kamakura = PlaceLocation(35.3167, 139.5358);

Plan plan({
  List<String> placeIds = const ['daibutsu'],
  String address = '',
  String? startTime = '10:00',
  DateTime? endDate,
}) => Plan(
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
  id: 'p1',
  title: '鎌倉の大仏',
  date: DateTime(2024, 5, 11),
  endDate: endDate,
  createdBy: 'me',
  startTime: startTime,
  placeIds: placeIds,
  address: address,
);

AppData data(Plan p) => seededData(withPartner: true).copyWith(
  places: [
    Place(
      updatedAt: DateTime(2024, 4, 1),
      id: 'daibutsu',
      name: '高徳院',
      address: '神奈川県鎌倉市',
      location: kamakura,
      addedBy: 'me',
      createdAt: DateTime(2024, 4, 1),
    ),
  ],
  plans: [p],
);

void main() {
  Future<MemoryAppRepository> open(
    WidgetTester t,
    Plan p, {
    List<({MapTarget target, bool route})>? opened,
  }) async {
    final repo = MemoryAppRepository(data(p));
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: repo,
          openedMaps: opened,
          mapView: (_) => const SizedBox.expand(),
        ),
      ),
    );
    await t.pumpAndSettle();
    t
        .state<NavigatorState>(find.byType(Navigator).first)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => const PlanDetailScreen(planId: 'p1'),
          ),
        );
    await t.pumpAndSettle();
    return repo;
  }

  testWidgets('日付と時刻・題・行く場所が並び、場所の名前を押すと場所の詳細', (t) async {
    await open(t, plan());
    expect(find.text('5月11日(土)  10:00'), findsOneWidget);
    expect(find.text('鎌倉の大仏'), findsOneWidget);
    expect(find.text('行く場所'), findsOneWidget);
    expect(find.text('神奈川県鎌倉市'), findsOneWidget);
    // 予定の詳細では、場所の位置は変えない
    expect(find.byKey(const Key('place.pickLocation')), findsNothing);

    await t.tap(find.byKey(const Key('placeCard.daibutsu')));
    await t.pumpAndSettle();
    expect(find.byType(PlaceDetailScreen), findsOneWidget);
  });

  testWidgets('何日も続く予定は、初日から最後の日まで', (t) async {
    await open(t, plan(startTime: null, endDate: DateTime(2024, 5, 13)));
    expect(find.text('5月11日(土)〜5月13日(月)'), findsOneWidget);
  });

  testWidgets('「地図で見る」「経路」で、場所の位置を地図のアプリで開く', (t) async {
    final opened = <({MapTarget target, bool route})>[];
    await open(t, plan(), opened: opened);
    await t.tap(find.byKey(const Key('placeCard.daibutsu.openMap')));
    await t.tap(find.byKey(const Key('placeCard.daibutsu.route')));
    expect(opened.map((o) => (o.target.location, o.route)), [
      (kamakura, false),
      (kamakura, true),
    ]);
  });

  testWidgets('行きたい場所がなく住所だけなら、住所と「地図で見る」「経路」', (t) async {
    final opened = <({MapTarget target, bool route})>[];
    await open(
      t,
      plan(placeIds: [], address: '東京都台東区'),
      opened: opened,
    );
    expect(find.text('東京都台東区'), findsOneWidget);
    await t.tap(find.byKey(const Key('planDetail.route')));
    expect(opened.single.target.address, '東京都台東区');
    expect(opened.single.route, isTrue);
  });

  testWidgets('場所も住所もなければ、行く場所の節は出さない', (t) async {
    await open(t, plan(placeIds: []));
    expect(find.text('行く場所'), findsNothing);
  });

  testWidgets('「⋯」の編集でシートが開き、直すと詳細にも出る', (t) async {
    final repo = await open(t, plan());
    await t.tap(find.byKey(const Key('planDetail.more')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('planDetail.edit')));
    await t.pumpAndSettle();
    // シートには削除を置かない (削除は詳細の「⋯」から)
    expect(find.byKey(const Key('plan.delete')), findsNothing);
    await t.enterText(find.byKey(const Key('plan.title')), '大仏');
    await t.tap(find.byKey(const Key('plan.save')));
    await t.pumpAndSettle();
    expect(repo.data!.plans.single.title, '大仏');
    expect(find.byKey(const Key('planDetail.title')), findsOneWidget);
    expect(find.text('大仏'), findsOneWidget);
  });

  testWidgets('開いているあいだに消えたら「この予定は削除されました」', (t) async {
    final repo = await open(t, plan());
    await repo.deletePlan('p1');
    await t.pumpAndSettle();
    expect(find.text('この予定は削除されました'), findsOneWidget);
  });

  group('地図のアプリの URL', () {
    const at = (name: '高徳院', address: '神奈川県鎌倉市', location: kamakura);
    const noLocation = (name: '高徳院', address: '神奈川県鎌倉市', location: null);
    const nameOnly = (name: '高徳院', address: '', location: null);

    test('Google マップのアプリ (iPhone に入っているとき)', () {
      expect(
        mapSearchUri(MapApp.googleApp, at).toString(),
        'comgooglemaps://?q=35.3167%2C139.5358',
      );
      expect(
        mapRouteUri(MapApp.googleApp, at).toString(),
        'comgooglemaps://?daddr=35.3167%2C139.5358',
      );
    });

    test('Apple マップ (Google マップが入っていないとき) は、位置にピンを立てて名前を付ける', () {
      final search = mapSearchUri(MapApp.apple, at);
      expect(search.host, 'maps.apple.com');
      expect(search.queryParameters, {'ll': '35.3167,139.5358', 'q': '高徳院'});
      expect(mapRouteUri(MapApp.apple, at)!.queryParameters, {
        'daddr': '35.3167,139.5358',
      });
    });

    test('位置がなければ名前と住所で探し、道順は住所へ', () {
      expect(mapSearchUri(MapApp.apple, noLocation).queryParameters, {
        'q': '高徳院 神奈川県鎌倉市',
      });
      expect(mapRouteUri(MapApp.googleWeb, noLocation)!.queryParameters, {
        'api': '1',
        'destination': '神奈川県鎌倉市',
      });
    });

    test('名前だけでは道順を出さない', () {
      expect(canRoute(nameOnly), isFalse);
      expect(mapRouteUri(MapApp.apple, nameOnly), isNull);
      expect(mapSearchUri(MapApp.googleWeb, nameOnly).queryParameters, {
        'api': '1',
        'query': '高徳院',
      });
    });
  });
}
