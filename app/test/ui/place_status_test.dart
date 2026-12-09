// 行きたい場所の、予定と思い出の状態 (docs/DESIGN.md「05 場所詳細」): 一覧と詳しい画面に出し、
// 予定がある場所では「予定を見る」でカレンダーのその日を開く。予定に入れたあとは「元に戻す」で取り消せる。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/hint_store.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/calendar_tab.dart';
import 'package:odekake_techo/ui/make_memory_screen.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

Place place(String id, String name) => Place(
  updatedAt: DateTime(2024, 4, 1),
  id: id,
  name: name,
  addedBy: 'me',
  createdAt: DateTime(2024, 4, 1),
);

AppData data() {
  final d = seededData(withPartner: true);
  return d.copyWith(
    places: [place('kamakura', '鎌倉'), place('aquarium', '水族館')],
    plans: [
      Plan(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'p1',
        title: '鎌倉',
        date: DateTime(2024, 5, 11),
        createdBy: 'me',
        placeIds: ['kamakura'],
      ),
      // 過ぎた予定は「行く予定」に数えない
      Plan(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'p0',
        title: '水族館',
        date: DateTime(2024, 4, 20),
        createdBy: 'me',
        placeIds: ['aquarium'],
      ),
    ],
    memories: [
      Memory(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'm1',
        title: '水族館',
        date: DateTime(2024, 4, 20),
        createdBy: 'you',
        placeIds: ['aquarium'],
      ),
    ],
  );
}

/// 「行った」の方に切り替える。
Future<void> openVisited(WidgetTester t) async {
  await t.tap(find.byKey(const Key('places.filter.visited')));
  await t.pumpAndSettle();
}

/// 切り替えの札 [key] に、数 [count] が添えてあること。
void expectTabCount(String key, int count) => expect(
  find.descendant(of: find.byKey(Key(key)), matching: find.text('$count')),
  findsOneWidget,
);

void main() {
  testWidgets('一覧に、予定の日と行った日を出す', (t) async {
    await t.pumpWidget(
      testApp(testOverrides(repo: MemoryAppRepository(data()))),
    );
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    expect(placeStatus('5月11日(土)に行く予定'), findsOneWidget);
    // はじめは、まだ行っていない場所だけが並ぶ。「行った」に切り替えると、行った場所だけになる
    expect(placeStatus('4月20日(土)に行った'), findsNothing);
    expectTabCount('places.filter.todo', 1);
    expectTabCount('places.filter.visited', 1);
    await openVisited(t);
    expect(placeStatus('4月20日(土)に行った'), findsOneWidget);
    expect(find.text('鎌倉'), findsNothing);
    await t.tap(find.byKey(const Key('places.filter.todo')));
    await t.pumpAndSettle();
    expect(find.text('鎌倉'), findsOneWidget);
  });

  testWidgets('思い出がなくても、予定の日が過ぎたら「行った」に入り、詳細から思い出にできる', (t) async {
    final d = data();
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: MemoryAppRepository(
            d.copyWith(
              places: [...d.places, place('zoo', '動物園')],
              plans: [
                ...d.plans,
                Plan(
                  createdAt: DateTime(2024),
                  updatedAt: DateTime(2024),
                  id: 'p2',
                  title: '動物園',
                  date: DateTime(2024, 4, 27),
                  createdBy: 'you',
                  placeIds: ['zoo'],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    expect(find.text('動物園'), findsNothing);
    expectTabCount('places.filter.visited', 2);
    await openVisited(t);
    expect(placeStatus('4月27日(土)に行った'), findsOneWidget);

    await t.tap(find.text('動物園'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('place.visited')), findsOneWidget);
    await t.tap(find.byKey(const Key('place.makeMemory')));
    await t.pumpAndSettle();
    expect(find.byType(MakeMemoryScreen), findsOneWidget);
  });

  testWidgets('思い出にした予定の場所には、「思い出にする」を出さない', (t) async {
    await t.pumpWidget(
      testApp(testOverrides(repo: MemoryAppRepository(data()))),
    );
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    await openVisited(t);
    await t.tap(find.text('水族館'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('place.visited')), findsOneWidget);
    expect(find.byKey(const Key('place.makeMemory')), findsNothing);
  });

  testWidgets('行った場所だけが残っているときは、そのことを出す', (t) async {
    final d = data();
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: MemoryAppRepository(
            d.copyWith(places: [d.places.firstWhere((p) => p.name == '水族館')]),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    expect(find.byKey(const Key('places.filterEmpty')), findsOneWidget);
    expect(find.text('行きたい場所はすべて行きました。'), findsOneWidget);
    await openVisited(t);
    expect(find.byKey(const Key('places.filterEmpty')), findsNothing);
    expect(find.text('水族館'), findsOneWidget);
  });

  testWidgets('予定がある場所は「予定を見る」でカレンダーのその日を開く。「ほかの日にも行く」は出さない', (t) async {
    await t.pumpWidget(
      testApp(testOverrides(repo: MemoryAppRepository(data()))),
    );
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    await t.tap(find.text('鎌倉'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('place.planned')), findsOneWidget);
    expect(find.text('5月11日(土)に行く予定'), findsOneWidget);
    expect(find.byKey(const Key('place.viewPlan')), findsOneWidget);

    expect(find.byKey(const Key('place.schedule')), findsNothing);

    await t.tap(find.byKey(const Key('place.viewPlan')));
    await t.pumpAndSettle();
    expect(find.byType(CalendarTab).hitTestable(), findsOneWidget);
    // 予定の一覧は月の表の下にあるので、見えるところまで送る
    await t.scrollUntilVisible(
      find.byKey(const Key('calendar.plan.p1')),
      200,
      scrollable: find
          .descendant(
            of: find.byType(CalendarTab),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.byKey(const Key('calendar.plan.p1')), findsOneWidget);
  });

  testWidgets('行ったことがあり予定のない場所は「行った」と出し、「この日行く」は出さない (行ったのに「行く」は矛盾するので)', (
    t,
  ) async {
    await t.pumpWidget(
      testApp(testOverrides(repo: MemoryAppRepository(data()))),
    );
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    await openVisited(t);
    await t.tap(find.text('水族館'));
    await t.pumpAndSettle();
    expect(find.text('4月20日(土)に行った'), findsOneWidget);
    expect(find.byKey(const Key('place.viewPlan')), findsNothing);
    expect(find.byKey(const Key('place.schedule')), findsNothing);
  });

  testWidgets('予定に入れたあと「元に戻す」を押すと、その予定を消す', (t) async {
    final d = data();
    final repo = MemoryAppRepository(
      d.copyWith(places: [...d.places, place('zoo', '動物園')]),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    await t.tap(find.text('動物園'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('place.schedule')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('datePick.suggestion0')));
    await t.pumpAndSettle();
    expect(repo.data!.plans, hasLength(3));

    await t.tap(find.byKey(const Key('datePick.undo')));
    await t.pumpAndSettle();
    expect(repo.data!.plans.map((p) => p.id), ['p1', 'p0']);
  });

  testWidgets('相手が保存した場所には「{相手}が保存」と出す。自分の場所には出さない。ハートのボタンはない', (t) async {
    final d = seededData(withPartner: true);
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: MemoryAppRepository(
            d.copyWith(
              places: [
                Place(
                  updatedAt: DateTime(2024, 4, 2),
                  id: 'y',
                  name: '相手のカフェ',
                  tag: PlaceTag.food,
                  addedBy: 'you',
                  createdAt: DateTime(2024, 4, 2),
                ),
                place('m', '自分の公園'),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    expect(find.text('けんたが保存'), findsOneWidget);
    expect(find.textContaining('さきが保存'), findsNothing);
    expect(find.byIcon(Icons.favorite_border), findsNothing);

    await t.tap(find.text('相手のカフェ'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('place.savedBy')), findsOneWidget);
    expect(find.text('けんたが4月2日(火)に保存'), findsOneWidget);
    expect(find.text('ご飯'), findsOneWidget);
  });

  // 「行かなかった」は端末に記録してある。起動し直したあとも (この起動で押していなくても)、
  // 一覧・詳細・場所を選ぶ一覧のどれも「行った」に数えない
  testWidgets('「行かなかった」を押した予定の場所は、どの画面でも「行った」にしない', (t) async {
    final d = data();
    final hints = MemoryHintStore()..dismissed.add('skipMemory.p2');
    await t.pumpWidget(
      testApp(
        testOverrides(
          hints: hints,
          repo: MemoryAppRepository(
            d.copyWith(
              places: [...d.places, place('zoo', '動物園')],
              plans: [
                ...d.plans,
                Plan(
                  createdAt: DateTime(2024),
                  updatedAt: DateTime(2024),
                  id: 'p2',
                  title: '動物園',
                  date: DateTime(2024, 4, 27),
                  createdBy: 'you',
                  placeIds: ['zoo'],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    expect(find.text('動物園'), findsOneWidget);
    expect(placeStatus('4月27日(土)に行った'), findsNothing);
    expectTabCount('places.filter.visited', 1);

    await t.tap(find.text('動物園'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('place.visited')), findsNothing);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();

    await openTab(t, 'カレンダー');
    await t.tap(find.byType(FloatingActionButton));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('plan.place')));
    await t.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('place.pick.zoo')),
        matching: find.textContaining('行った'),
      ),
      findsNothing,
    );
  });
}

/// 行きたい一覧の切符は、行く日・行った日を半券に数字で出し、「◯日に行く予定」は切符の読み上げで読む。
Finder placeStatus(String text) =>
    find.bySemanticsLabel(RegExp(RegExp.escape(text)));
