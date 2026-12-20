// 個人の予定 (docs/DESIGN.md「07 個人の予定」)。ふたりの予定と同じカレンダーに入れ、相手にも見えるが、
// 直せる・消せるのは持ち主だけ。おでかけには数えない。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/calendar_tab.dart';
import 'package:odekake_techo/ui/diary_calendar.dart';
import 'package:odekake_techo/ui/plan_detail_screen.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

void main() {
  // fixedToday は 2024-05-01 (水)。me はさき、you はけんた
  Plan personal({
    String id = 'mine',
    String owner = 'me',
    DateTime? date,
    String title = '歯医者',
  }) => Plan(
    createdAt: DateTime(2024),
    updatedAt: DateTime(2024),
    id: id,
    title: title,
    date: date ?? DateTime(2024, 5, 4),
    createdBy: owner,
    owner: owner,
  );

  Plan outing() => Plan(
    createdAt: DateTime(2024),
    updatedAt: DateTime(2024),
    id: 'outing',
    title: '水族館',
    date: DateTime(2024, 5, 11),
    createdBy: 'me',
  );

  Future<void> scrollTo(WidgetTester t, Finder f) async {
    await t.scrollUntilVisible(
      f,
      200,
      scrollable: find
          .descendant(
            of: find.byType(CalendarTab),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await t.pumpAndSettle();
  }

  Future<void> openDetail(WidgetTester t, String id) async {
    t
        .state<NavigatorState>(find.byType(Navigator).first)
        .push(
          MaterialPageRoute<void>(builder: (_) => PlanDetailScreen(planId: id)),
        );
    await t.pumpAndSettle();
  }

  testWidgets('シートで「自分の予定」を選ぶと、行きたい場所の欄を隠し、自分の個人の予定として足す', (t) async {
    final repo = MemoryAppRepository(seededData(withPartner: true));
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');
    await t.tap(find.byKey(const Key('calendar.add')));
    await t.pumpAndSettle();

    // はじめは「ふたりの予定」で、行きたい場所を選べる
    expect(find.byKey(const Key('plan.place')), findsOneWidget);
    expect(find.byKey(const Key('plan.personalHint')), findsNothing);
    await t.tap(find.byKey(const Key('plan.owner.me')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('plan.place')), findsNothing);
    expect(find.text('相手のカレンダーにも出ます。直したり削除したりできるのは自分だけです。'), findsOneWidget);

    await t.enterText(find.byKey(const Key('plan.title')), '歯医者');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('plan.save')));
    await t.pumpAndSettle();
    final added = repo.data!.plans.single;
    expect(added.owner, 'me');
    expect(added.placeIds, isEmpty);
    expect(added.toJson()['owner'], 'me');
  });

  testWidgets('月の表では塗らずに灰色の輪、一覧には「自分の予定」「けんたの予定」を添える', (t) async {
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: MemoryAppRepository(
            seededData(withPartner: true).copyWith(
              plans: [
                personal(),
                personal(
                  id: 'his',
                  owner: 'you',
                  date: DateTime(2024, 5, 6),
                  title: '出張',
                ),
                outing(),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');

    Color? fill(String day) {
      final box = t.widget<Container>(
        find
            .descendant(
              of: find.byKey(Key('calendar.day.$day')),
              matching: find.byType(Container),
            )
            .first,
      );
      return (box.decoration as BoxDecoration?)?.color;
    }

    Finder dots(String day) => find.descendant(
      of: find.byKey(Key('calendar.day.$day')),
      matching: find.byType(CalendarDot),
    );

    final scheme = Theme.of(t.element(find.byType(CalendarTab))).colorScheme;
    // 個人の予定の日は塗らない (ふたりの予定の日だけ薄い青緑)
    expect(fill('5-4'), isNull);
    expect(fill('5-11'), diaryDayFill(scheme));
    expect(dots('5-4'), findsOneWidget);
    expect(dots('5-6'), findsOneWidget);
    // 読み上げでも、個人の予定の日と分かる
    expect(find.bySemanticsLabel(RegExp('5月4日\\(土\\).*個人の予定')), findsOneWidget);

    await scrollTo(t, find.byKey(const Key('calendar.plan.his')));
    expect(
      find.descendant(
        of: find.byKey(const Key('calendar.plan.mine')),
        matching: find.text('自分の予定'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('calendar.plan.his')),
        matching: find.text('けんたの予定'),
      ),
      findsOneWidget,
    );
    // 個人の予定は、ふたりの予定の一覧に混ぜず、下の「個人の予定」の節に並べる
    expect(find.text('2024年5月の個人の予定'), findsOneWidget);
    expect(
      find.byKey(const Key('calendar.personal.2024-05-04')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('calendar.personal.2024-05-06')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('calendar.entry.2024-05-04')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('calendar.entry.2024-05-11')),
        matching: find.byKey(const Key('calendar.plan.outing')),
      ),
      findsOneWidget,
    );
    expect(
      t.getTopLeft(find.byKey(const Key('calendar.personal.2024-05-04'))).dy,
      greaterThan(
        t.getTopLeft(find.byKey(const Key('calendar.entry.2024-05-11'))).dy,
      ),
    );
  });

  testWidgets('個人の予定がない月は、個人の予定の節を出さない', (t) async {
    final repo = MemoryAppRepository(
      seededData(withPartner: true).copyWith(plans: [outing()]),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');
    await scrollTo(t, find.byKey(const Key('calendar.plan.outing')));
    expect(find.text('2024年5月の個人の予定'), findsNothing);
  });

  testWidgets('相手の個人の予定は、詳細に「⋯」を出さず、長押しでも消せない', (t) async {
    final repo = MemoryAppRepository(
      seededData(withPartner: true).copyWith(
        plans: [personal(id: 'his', owner: 'you', title: '出張')],
      ),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');
    await scrollTo(t, find.byKey(const Key('calendar.plan.his')));
    await t.longPress(find.byKey(const Key('calendar.plan.his')));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(repo.data!.plans, hasLength(1));

    await openDetail(t, 'his');
    expect(find.text('けんたの予定'), findsOneWidget);
    expect(find.byKey(const Key('planDetail.more')), findsNothing);
    // 個人の予定には行く場所を付けないので、「行く場所を追加」も出さない
    expect(find.byKey(const Key('planDetail.addPlace')), findsNothing);
  });

  testWidgets('自分の個人の予定は直せて、ふたりの予定に戻せる。過ぎても「思い出にする」は出さない', (t) async {
    final repo = MemoryAppRepository(
      seededData(withPartner: true)
          .copyWith(plans: [personal(date: DateTime(2024, 4, 29))]),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openDetail(t, 'mine');
    expect(find.text('自分の予定'), findsOneWidget);
    expect(find.byKey(const Key('planDetail.makeMemory')), findsNothing);

    await t.tap(find.byKey(const Key('planDetail.more')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('planDetail.edit')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('plan.owner.pair')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('plan.place')), findsOneWidget);
    await t.tap(find.byKey(const Key('plan.save')));
    await t.pumpAndSettle();
    expect(repo.data!.plans.single.owner, isNull);
  });

  testWidgets('ホームの次のおでかけには出さず、「今後の予定」の行にだれの予定かを添えて出す', (t) async {
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: MemoryAppRepository(
            seededData(withPartner: true)
                .copyWith(plans: [personal(), outing()]),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    // 個人の予定 (5/4) の方が近いが、次のおでかけは水族館 (5/11)
    expect(
      find.descendant(
        of: find.byKey(const Key('home.nextPlan')),
        matching: find.text('水族館'),
      ),
      findsOneWidget,
    );
    await t.scrollUntilVisible(
      find.byKey(const Key('home.upcoming.mine')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('home.upcoming.mine')),
        matching: find.text('自分の予定'),
      ),
      findsOneWidget,
    );
  });
}
