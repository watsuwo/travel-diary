// 予定の詳細と地図のアプリ (docs/DESIGN.md「07 予定の詳細と地図アプリ」)。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/map_links.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/place_detail_screen.dart';
import 'package:odekake_techo/ui/plan_detail_screen.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

const kamakura = PlaceLocation(35.3167, 139.5358);

Plan plan({
  List<String> placeIds = const ['daibutsu'],
  String address = '',
  String? startTime = '10:00',
  DateTime? endDate,
  String createdBy = 'me',
  String memo = '',
}) => Plan(
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
  id: 'p1',
  title: '鎌倉の大仏',
  date: DateTime(2024, 5, 11),
  endDate: endDate,
  createdBy: createdBy,
  startTime: startTime,
  placeIds: placeIds,
  address: address,
  memo: memo,
);

AppData data(Plan p, {List<Memory> memories = const []}) =>
    seededData(withPartner: true).copyWith(
      memories: memories,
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
    List<Memory> memories = const [],
    DateTime? now,
  }) async {
    final repo = MemoryAppRepository(data(p, memories: memories));
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: repo,
          now: now,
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
    expect(find.text('5月11日(土)  10:00・あと10日'), findsOneWidget);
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
    expect(find.text('5月11日(土)〜5月13日(月)・あと10日'), findsOneWidget);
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

  testWidgets('場所も住所もなければ、「行く場所を追加」で編集のシートを開く', (t) async {
    await open(t, plan(placeIds: []));
    expect(find.text('行く場所'), findsOneWidget);
    await t.tap(find.byKey(const Key('planDetail.addPlace')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('plan.save')), findsOneWidget);
  });

  testWidgets('だれが入れたかを出す (自分か、相手の名前)', (t) async {
    await open(t, plan());
    expect(find.text('自分が追加'), findsOneWidget);
  });

  testWidgets('相手が入れた予定は、相手の名前', (t) async {
    await open(t, plan(createdBy: 'you'));
    expect(find.text('けんたが追加'), findsOneWidget);
  });

  group('予定の前と後 (docs/DESIGN.md「予定の詳細で、前と後にすること」)', () {
    final after = DateTime(2024, 5, 20, 10);

    testWidgets('予定の前は、思い出にするカードを出さない', (t) async {
      await open(t, plan());
      expect(find.byKey(const Key('planDetail.makeMemoryCard')), findsNothing);
    });

    testWidgets('何日も続く予定のあいだは「今日」。始まっていれば思い出にできる', (t) async {
      await open(
        t,
        plan(endDate: DateTime(2024, 5, 13)),
        now: DateTime(2024, 5, 12, 9),
      );
      expect(find.textContaining('・今日'), findsOneWidget);
      expect(
        find.byKey(const Key('planDetail.makeMemoryCard')),
        findsOneWidget,
      );
    });

    testWidgets('終わったら「思い出にする？」。押すと、その予定から思い出を作る画面', (t) async {
      await open(t, plan(), now: after);
      expect(find.textContaining('9日前'), findsOneWidget);
      await t.tap(find.byKey(const Key('planDetail.makeMemory')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('memory.title')), findsOneWidget);
      expect(find.text('鎌倉の大仏'), findsWidgets);
    });

    testWidgets('「行かなかった」を押すと、カードの代わりに「行かなかった予定」と、あとから思い出にするボタン', (t) async {
      await open(t, plan(), now: after);
      await t.tap(find.byKey(const Key('planDetail.skipMemory')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('planDetail.makeMemoryCard')), findsNothing);
      expect(find.text('行かなかった予定'), findsOneWidget);
      expect(find.byKey(const Key('planDetail.makeMemory')), findsOneWidget);
    });

    testWidgets('思い出にしたら、その思い出を出し、押すと思い出の詳細', (t) async {
      await open(
        t,
        plan(),
        now: after,
        memories: [
          Memory(
            id: 'm1',
            title: '大仏さま',
            date: DateTime(2024, 5, 11),
            createdBy: 'you',
            createdAt: DateTime(2024, 5, 12),
            updatedAt: DateTime(2024, 5, 12),
            planId: 'p1',
          ),
        ],
      );
      expect(find.byKey(const Key('planDetail.makeMemoryCard')), findsNothing);
      expect(find.text('思い出'), findsOneWidget);
      await t.tap(find.byKey(const Key('planDetail.memory.m1')));
      await t.pumpAndSettle();
      expect(find.text('大仏さま'), findsOneWidget);
      expect(find.byKey(const Key('memory.addPhoto')), findsOneWidget);
    });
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

  testWidgets('メモがあれば「メモ」の節に出す。なければ節を出さない', (t) async {
    await open(t, plan(memo: '10時に北鎌倉駅\nおにぎりを持っていく'));
    expect(find.text('メモ'), findsOneWidget);
    expect(
      t.widget<SelectableText>(find.byKey(const Key('planDetail.memo'))).data,
      '10時に北鎌倉駅\nおにぎりを持っていく',
    );
  });

  testWidgets('メモのない予定は、メモの節を出さない', (t) async {
    await open(t, plan());
    expect(find.byKey(const Key('planDetail.memo')), findsNothing);
    expect(find.text('メモ'), findsNothing);
  });

  testWidgets('編集のシートでメモを書くと詳細に出て、消すとなくなる', (t) async {
    final repo = await open(t, plan());
    Future<void> edit(String memo) async {
      await t.tap(find.byKey(const Key('planDetail.more')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('planDetail.edit')));
      await t.pumpAndSettle();
      final field = find.byKey(const Key('plan.memo'));
      await t.ensureVisible(field);
      await t.enterText(field, memo);
      await t.pumpAndSettle();
      final save = find.byKey(const Key('plan.save'));
      await t.ensureVisible(save);
      await t.tap(save);
      await t.pumpAndSettle();
    }

    await edit('  水着を持っていく  ');
    // 前後の空白は外す
    expect(repo.data!.plans.single.memo, '水着を持っていく');
    expect(find.byKey(const Key('planDetail.memo')), findsOneWidget);
    // シートを開き直すと、書いたメモが入っている
    await t.tap(find.byKey(const Key('planDetail.more')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('planDetail.edit')));
    await t.pumpAndSettle();
    expect(
      t.widget<TextField>(find.byKey(const Key('plan.memo'))).controller!.text,
      '水着を持っていく',
    );
    await t.tap(find.byKey(const Key('plan.close')));
    await t.pumpAndSettle();
    await edit('');
    expect(repo.data!.plans.single.memo, '');
    expect(find.byKey(const Key('planDetail.memo')), findsNothing);
  });

  testWidgets('カレンダーから足すときもメモを書ける。書きかけで閉じると確かめる', (t) async {
    final repo = MemoryAppRepository(seededData(withPartner: true));
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');
    await t.tap(find.byKey(const Key('calendar.add')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('plan.title')), '水族館');
    final memo = find.byKey(const Key('plan.memo'));
    await t.ensureVisible(memo);
    await t.enterText(memo, 'イルカショーは14時');
    await t.pumpAndSettle();
    final save = find.byKey(const Key('plan.save'));
    await t.ensureVisible(save);
    await t.tap(save);
    await t.pumpAndSettle();
    expect(
      repo.data!.plans.singleWhere((p) => p.title == '水族館').memo,
      'イルカショーは14時',
    );
    // メモだけ書いて閉じようとすると、書きかけを捨てるか確かめる
    await t.tap(find.byKey(const Key('calendar.add')));
    await t.pumpAndSettle();
    await t.ensureVisible(memo);
    await t.enterText(memo, 'あとで');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('plan.close')));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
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
