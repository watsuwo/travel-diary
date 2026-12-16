// 02 ホームのいちばん上の面 (docs/DESIGN.md「02 ホーム: 見た目」): おでかけの状態で主役を 1 つにする。
// 予定がなければ、空いている週末と行きたい場所 1 つから、その場で予定にできる。
// まだ答えていない今日の質問は目立たせ、これからの予定と記念日は地の上に日付の順で並べる。
import 'package:flutter/rendering.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';

import '../support/fakes.dart';

Place place(String id, String name, String by, int day) => Place(
  updatedAt: DateTime(2024, 4, day),
  id: id,
  name: name,
  tag: PlaceTag.food,
  addedBy: by,
  createdAt: DateTime(2024, 4, day),
);

void main() {
  testWidgets('予定がなければ、空いている週末と行きたい場所を出し、その場で予定に入れられる (元に戻せる)', (t) async {
    final repo = MemoryAppRepository(
      seededData(withPartner: true).copyWith(
        places: [
          place('old', '古い店', 'me', 1),
          place('new', '海辺のカフェ', 'you', 20),
        ],
        // 5/4 (土) は端末カレンダーで予定あり
        busy: {
          'you': {DateTime(2024, 5, 4)},
        },
      ),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();

    expect(find.text('次はどこ行く？'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && w.data?.replaceAll('\u2060', '') == '5月5日(日)は予定なし',
      ),
      findsOneWidget,
    );
    // 新しく保存した順。相手が保存した場所は、だれが保存したかを出す
    expect(find.byKey(const Key('home.suggest.place.new')), findsOneWidget);
    expect(find.text('けんたが保存'), findsOneWidget);

    await t.tap(find.byKey(const Key('home.suggest.another')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.suggest.place.old')), findsOneWidget);

    await t.tap(find.byKey(const Key('home.suggest.schedule')));
    await t.pumpAndSettle();
    final plan = repo.data!.plans.single;
    expect(plan.title, '古い店');
    expect(plan.firstPlaceId, 'old');
    expect(plan.date, DateTime(2024, 5, 5));
    expect(find.text('5月5日(日)の予定に入れました'), findsOneWidget);
    // 予定が入ったので、面は次のおでかけになる
    expect(find.byKey(const Key('home.nextPlan')), findsOneWidget);

    await t.tap(find.byKey(const Key('home.suggest.undo')));
    await t.pumpAndSettle();
    expect(repo.data!.plans, isEmpty);
  });

  testWidgets('空いている日が会期の外のイベントは、候補に出さない (その場で予定に入れてしまうため)', (t) async {
    Place event(String id, String name, DateTime from, DateTime until) => Place(
      updatedAt: DateTime(2024, 4, 25),
      id: id,
      name: name,
      tag: PlaceTag.sightseeing,
      addedBy: 'you',
      createdAt: DateTime(2024, 4, 25),
      eventId: 'e-$id',
      startsOn: from,
      endsOn: until,
    );
    final repo = MemoryAppRepository(
      seededData(withPartner: true).copyWith(
        places: [
          place('cafe', '海辺のカフェ', 'me', 1),
          // 空いている日 (5/4) より後に始まる・前に終わる
          event('later', '夏祭り', DateTime(2024, 7, 1), DateTime(2024, 7, 3)),
          event('over', '春の市', DateTime(2024, 4, 1), DateTime(2024, 5, 3)),
          // 会期の中
          event('now', '花の展示', DateTime(2024, 5, 1), DateTime(2024, 5, 6)),
        ],
      ),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();

    final shown = <String>{};
    for (var i = 0; i < 3; i++) {
      for (final id in ['cafe', 'later', 'over', 'now']) {
        if (find.byKey(Key('home.suggest.place.$id')).evaluate().isNotEmpty) {
          shown.add(id);
        }
      }
      await t.tap(find.byKey(const Key('home.suggest.another')));
      await t.pumpAndSettle();
    }
    expect(shown, {'cafe', 'now'});
  });

  testWidgets('行きたい場所がなければ、保存するよう案内する', (t) async {
    await t.pumpWidget(
      testApp(
        testOverrides(repo: MemoryAppRepository(seededData(withPartner: true))),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('行きたい場所を保存すると、ここに候補が出ます。'), findsOneWidget);
    expect(find.byKey(const Key('home.suggest.openPlaces')), findsOneWidget);
    expect(find.byKey(const Key('home.suggest.schedule')), findsNothing);
  });

  testWidgets('予定があれば面は次のおでかけ。ほかの予定と 1 か月以内の記念日は「これから」に日付の順で並べる', (t) async {
    Plan plan(String id, String title, int day) => Plan(
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      id: id,
      title: title,
      date: DateTime(2024, 5, day),
      createdBy: 'me',
    );
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: MemoryAppRepository(
            seededData(withPartner: true).copyWith(
              plans: [plan('a', '水族館', 4), plan('b', '花火', 20)],
              specialDays: [
                SpecialDay(
                  createdAt: DateTime(2024),
                  updatedAt: DateTime(2024),
                  id: 'bd',
                  kind: SpecialDayKind.birthday,
                  title: 'けんた',
                  date: DateTime(1998, 5, 14),
                  createdBy: 'you',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.nextPlan')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('home.hero')),
        matching: find.text('水族館'),
      ),
      findsOneWidget,
    );
    // 読み上げでも、切符を押してカレンダーを開ける (中の読み上げをまとめても「押す」は残す)
    final semantics = t.ensureSemantics();
    final node = t.getSemantics(find.byKey(const Key('home.nextPlan')));
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    semantics.dispose();

    final today = find.byKey(const Key('home.today'));
    expect(
      find.descendant(
        of: today,
        matching: find.byKey(const Key('home.nextAnniversary')),
      ),
      findsOneWidget,
    );
    expect(
      t.getTopLeft(today).dy,
      lessThan(t.getTopLeft(find.byKey(const Key('home.hero'))).dy),
    );

    await t.scrollUntilVisible(
      find.byKey(const Key('home.upcoming.b')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // 面に出した予定は、これからに重ねない。今日 (5/1) は付き合って 1 か月の記念日
    expect(find.byKey(const Key('home.upcoming.a')), findsNothing);
    final y = [
      'home.nextSpecialDay',
      'home.upcoming.b',
    ].map((k) => t.getTopLeft(find.byKey(Key(k))).dy).toList();
    expect(y, orderedEquals([...y]..sort()));
    expect(find.text('けんたの26歳の誕生日'), findsOneWidget);
  });

  testWidgets('まだ答えていない今日の質問は、「答える」のボタン (青緑の線) のある節で出す', (t) async {
    await t.pumpWidget(
      testApp(
        testOverrides(repo: MemoryAppRepository(seededData(withPartner: true))),
      ),
    );
    await t.pumpAndSettle();
    final card = find.byKey(const Key('home.question'));
    await t.scrollUntilVisible(
      card,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.descendant(of: card, matching: find.byType(OutlinedButton)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('今日の質問')),
      findsOneWidget,
    );
  });
}
