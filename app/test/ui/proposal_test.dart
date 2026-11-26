// この日どう？ (docs/DESIGN.md の「06 日付を選ぶ: この日どう？」)。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/date_pick_screen.dart';

import '../support/fakes.dart';

final cafe = Place(
  id: 'cafe',
  name: '海辺のカフェ',
  tag: PlaceTag.food,
  addedBy: 'me',
  createdAt: DateTime(2024, 4, 1),
);

Proposal proposal({String by = 'you', DateTime? declinedAt}) => Proposal(
  id: 'pr1',
  title: '海辺のカフェ',
  placeId: 'cafe',
  dates: [DateTime(2024, 5, 4), DateTime(2024, 5, 11)],
  createdBy: by,
  createdAt: DateTime(2024, 4, 30, 12),
  declinedAt: declinedAt,
);

void main() {
  Future<MemoryAppRepository> openHome(WidgetTester t, AppData data) async {
    t.view.physicalSize = const Size(390, 844) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final repo = MemoryAppRepository(data);
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    return repo;
  }

  Future<void> openDatePick(WidgetTester t) async {
    Navigator.of(t.element(find.byKey(const Key('home.hero')))).push(
      MaterialPageRoute<void>(builder: (_) => DatePickScreen(place: cafe)),
    );
    await t.pumpAndSettle();
  }

  testWidgets('相手がいれば、候補を選んで「この日どう？」と聞く (3 日まで)', (t) async {
    final repo = await openHome(
      t,
      seededData(withPartner: true).copyWith(places: [cafe]),
    );
    await openDatePick(t);
    // 選ぶまでは聞けない
    expect(
      t.widget<FilledButton>(find.byKey(const Key('datePick.ask'))).onPressed,
      isNull,
    );
    for (final i in [0, 1, 2]) {
      await t.tap(find.byKey(Key('datePick.suggestion$i')));
    }
    await t.pump();
    expect(find.text('この日どう？と聞く(3日)'), findsOneWidget);
    // 3 日選ぶと、ほかの日は「ほかの日を選ぶ」で足しても選ばれない
    expect(
      t.widget<FilledButton>(find.byKey(const Key('datePick.ask'))).onPressed,
      isNotNull,
    );
    // 2 日以上なら、聞かずに決めることはできない
    expect(
      t.widget<TextButton>(find.byKey(const Key('datePick.decide'))).onPressed,
      isNull,
    );
    await t.tap(find.byKey(const Key('datePick.suggestion2')));
    await t.pump();
    await t.tap(find.byKey(const Key('datePick.ask')));
    await t.pumpAndSettle();

    final p = repo.data!.proposals.single;
    expect(p.placeId, 'cafe');
    expect(p.createdBy, 'me');
    // 2024-05-01 (水) の次の週末から 2 日
    expect(p.dates, [DateTime(2024, 5, 4), DateTime(2024, 5, 5)]);
    expect(repo.data!.plans, isEmpty);
    final askedNotice = find.text('けんたに「この日どう？」と聞きました');
    expect(askedNotice, findsOneWidget);
    // ホームに返事を待っているカード
    expect(find.text('けんたの返事を待っています'), findsOneWidget);
    expect(find.text('海辺のカフェ・5月4日(土)ほか'), findsOneWidget);

    // 聞いたことの知らせは、タブを移っても数秒で消える (出たままにならない)
    await t.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('思い出'),
      ),
    );
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(askedNotice, findsNothing);
  });

  testWidgets('1 日だけなら、聞かずに決めて予定に入れられる', (t) async {
    final repo = await openHome(
      t,
      seededData(withPartner: true).copyWith(places: [cafe]),
    );
    await openDatePick(t);
    await t.tap(find.byKey(const Key('datePick.suggestion0')));
    await t.pump();
    await t.tap(find.byKey(const Key('datePick.decide')));
    await t.pumpAndSettle();
    expect(repo.data!.plans.single.date, DateTime(2024, 5, 4));
    expect(repo.data!.proposals, isEmpty);
  });

  testWidgets('同じ場所でもう一度聞くと、前の「この日どう？」を置き換える', (t) async {
    final repo = await openHome(
      t,
      seededData(withPartner: true).copyWith(
        places: [cafe],
        proposals: [proposal(by: 'me')],
      ),
    );
    await openDatePick(t);
    await t.tap(find.byKey(const Key('datePick.suggestion1')));
    await t.pump();
    await t.tap(find.byKey(const Key('datePick.ask')));
    await t.pumpAndSettle();
    expect(repo.data!.proposals.single.dates, [DateTime(2024, 5, 5)]);
  });

  testWidgets('相手から届いたら、日付を押すと予定に入り、カードが消える', (t) async {
    final repo = await openHome(
      t,
      seededData(withPartner: true)
          .copyWith(places: [cafe], proposals: [proposal()]),
    );
    expect(find.text('けんたから「この日どう？」'), findsOneWidget);
    await t.tap(find.byKey(const Key('home.proposal.pr1.2024-05-11')));
    await t.pumpAndSettle();
    final plan = repo.data!.plans.single;
    expect(plan.date, DateTime(2024, 5, 11));
    expect(plan.createdBy, 'me');
    expect(plan.placeId, 'cafe');
    expect(repo.data!.proposals, isEmpty);
    expect(find.byKey(const Key('home.proposal.pr1')), findsNothing);
  });

  testWidgets('「どの日も都合が悪い」で印を付け、自分のホームからは消える', (t) async {
    final repo = await openHome(
      t,
      seededData(withPartner: true)
          .copyWith(places: [cafe], proposals: [proposal()]),
    );
    await t.tap(find.byKey(const Key('home.proposal.pr1.decline')));
    await t.pumpAndSettle();
    expect(repo.data!.proposals.single.isDeclined, isTrue);
    expect(find.byKey(const Key('home.proposal.pr1')), findsNothing);
  });

  testWidgets('断られたら、別の日を探すか閉じる。返事を待つあいだは取り消せる', (t) async {
    final repo = await openHome(
      t,
      seededData(withPartner: true).copyWith(
        places: [cafe],
        proposals: [proposal(by: 'me', declinedAt: DateTime(2024, 5, 1))],
      ),
    );
    expect(find.text('けんたは、どの日も都合が悪いようです'), findsOneWidget);
    await t.tap(find.byKey(const Key('home.proposal.pr1.another')));
    await t.pumpAndSettle();
    expect(find.byType(DatePickScreen), findsOneWidget);
    Navigator.of(t.element(find.byType(DatePickScreen))).pop();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('home.proposal.pr1.close')));
    await t.pumpAndSettle();
    expect(repo.data!.proposals, isEmpty);

    // 返事を待っているものは取り消せる
    await t.pumpWidget(const SizedBox());
    final repo2 = await openHome(
      t,
      seededData(withPartner: true).copyWith(
        places: [cafe],
        proposals: [proposal(by: 'me')],
      ),
    );
    await t.tap(find.byKey(const Key('home.proposal.pr1.cancel')));
    await t.pumpAndSettle();
    expect(repo2.data!.proposals, isEmpty);
  });

  test('保存の形: 日付だけを書き、古いデータ (項目がない) も読める', () {
    final p = proposal(declinedAt: DateTime(2024, 5, 2, 9));
    final json = p.toJson();
    expect(json['dates'], ['2024-05-04', '2024-05-11']);
    final back = Proposal.fromJson(json);
    expect(back.dates, p.dates);
    expect(back.declinedAt, p.declinedAt);
    expect(
      Proposal.fromJson({...json}..remove('declinedAt')).isDeclined,
      isFalse,
    );
    // 「この日どう？」を足す前のデータ
    final old = seededData().toJson()..remove('proposals');
    expect(AppData.fromJson(old).proposals, isEmpty);
  });

  testWidgets('カレンダーで、「この日どう？」の候補の日に四角い点が付き、その日を選ぶと候補が出る', (t) async {
    await openHome(
      t,
      seededData(withPartner: true)
          .copyWith(places: [cafe], proposals: [proposal()]),
    );
    await t.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('カレンダー'),
      ),
    );
    await t.pumpAndSettle();
    expect(
      find.byKey(const Key('calendar.proposal.2024-05-04')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('calendar.proposal.2024-05-11')),
      findsOneWidget,
    );
    expect(find.text('この日どう？の候補'), findsOneWidget);

    await t.tap(find.byKey(const Key('calendar.day.5-4')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('calendar.proposal.pr1')), findsOneWidget);
    expect(find.text('けんたから「この日どう？」'), findsWidgets);
  });

  testWidgets('断られた候補には、カレンダーの点を付けない', (t) async {
    await openHome(
      t,
      seededData(withPartner: true).copyWith(
        places: [cafe],
        proposals: [proposal(by: 'me', declinedAt: DateTime(2024, 4, 30, 18))],
      ),
    );
    await t.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('カレンダー'),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('calendar.proposal.2024-05-04')), findsNothing);
  });
}
