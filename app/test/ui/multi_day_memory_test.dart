// 何日も続いたお出かけの思い出 (docs/DESIGN.md「08 思い出の期間」)。
// 予定と同じく初日と最後の日を持ち、予定から作ると予定の期間を初めから入れる。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/make_memory_screen.dart';
import 'package:odekake_techo/ui/memory_detail_screen.dart';

import '../support/fakes.dart';

void main() {
  // fixedToday は 2024-05-01 (水)
  Plan trip(DateTime date, DateTime endDate) => Plan(
    createdAt: DateTime(2024),
    updatedAt: DateTime(2024),
    id: 'trip',
    title: '京都旅行',
    date: date,
    endDate: endDate,
    createdBy: 'me',
  );

  Future<MemoryAppRepository> open(
    WidgetTester t,
    Widget Function() screen, {
    List<Plan> plans = const [],
    List<Memory> memories = const [],
  }) async {
    final repo = MemoryAppRepository(
      seededData(
        withPartner: true,
      ).copyWith(plans: plans, memories: memories),
    );
    t.view.physicalSize = const Size(390, 844) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    Navigator.of(
      t.element(find.byKey(const Key('home.hero'))),
    ).push(MaterialPageRoute<void>(builder: (_) => screen()));
    await t.pumpAndSettle();
    return repo;
  }

  Finder dateField(String text) => find.descendant(
    of: find.byKey(const Key('memory.date')),
    matching: find.text(text),
  );

  testWidgets('何日も続いた予定から作ると、予定の期間を初めから入れて、そのまま残す', (t) async {
    final plan = trip(DateTime(2024, 4, 26), DateTime(2024, 4, 28));
    final repo = await open(
      t,
      () => MakeMemoryScreen(fromPlan: plan),
      plans: [plan],
    );
    expect(dateField('2024年4月26日(金)〜4月28日(日)'), findsOneWidget);

    await t.tap(find.byKey(const Key('memory.save')));
    await t.pumpAndSettle();
    final saved = repo.data!.memories.single;
    expect(saved.date, DateTime(2024, 4, 26));
    expect(saved.lastDay, DateTime(2024, 4, 28));
    expect(saved.toJson()['endDate'], '2024-04-28');
  });

  testWidgets('旅行の途中で作ると、最後の日は今日にする (あとで延ばせる)', (t) async {
    final plan = trip(DateTime(2024, 4, 30), DateTime(2024, 5, 3));
    final repo = await open(
      t,
      () => MakeMemoryScreen(fromPlan: plan),
      plans: [plan],
    );
    expect(dateField('2024年4月30日(火)〜5月1日(水)'), findsOneWidget);
    await t.tap(find.byKey(const Key('memory.save')));
    await t.pumpAndSettle();
    expect(repo.data!.memories.single.lastDay, DateTime(2024, 5, 1));
  });

  testWidgets('思い出の詳細は、何日も続いたら最後の日を添える。日を直しても日数はそのまま', (t) async {
    final memory = Memory(
      createdAt: DateTime(2024, 4, 28),
      updatedAt: DateTime(2024, 4, 28),
      id: 'm1',
      title: '京都旅行',
      date: DateTime(2024, 4, 26),
      endDate: DateTime(2024, 4, 28),
      createdBy: 'me',
    );
    await open(
      t,
      () => const MemoryDetailScreen(memoryId: 'm1'),
      memories: [memory],
    );
    expect(find.byKey(const Key('memory.period')), findsOneWidget);
    expect(find.text('4月28日(日)まで'), findsOneWidget);
  });

  test('最後の日がない古い思い出は、1 日の思い出として読む', () {
    final m = Memory.fromJson({
      'id': 'old',
      'title': '花火',
      'date': '2024-04-20',
      'createdBy': 'me',
      'createdAt': '2024-04-20T00:00:00.000',
      'updatedAt': '2024-04-20T00:00:00.000',
    });
    expect(m.multiDay, isFalse);
    expect(m.lastDay, DateTime(2024, 4, 20));
    expect(m.toJson()['endDate'], '2024-04-20');
    expect(m.covers(DateTime(2024, 4, 20, 15)), isTrue);
  });
}
