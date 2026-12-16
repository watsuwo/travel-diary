// 07 予定の同期: 設定で選んだ端末のカレンダーの予定を、ふたりの予定に写し続ける (docs/DESIGN.md「07 予定の同期」)。
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/device_calendar_source.dart';
import 'package:odekake_techo/data/plan_sync_store.dart';
import 'package:odekake_techo/domain/plan_import.dart';
import 'package:odekake_techo/state/plan_sync_controller.dart';
import 'package:odekake_techo/ui/home_shell.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

ExternalEvent ev(String id, String title, DateTime date, {String? time}) =>
    ExternalEvent(
      id: id,
      title: title,
      date: date,
      lastDay: date,
      startTime: time,
      calendarId: 'date',
    );

FakeCalendarSource calendar() => FakeCalendarSource(
  access: true,
  list: const [
    DeviceCalendarInfo(id: 'date', name: 'ふたり'),
    DeviceCalendarInfo(id: 'work', name: '仕事'),
  ],
  importable: {
    'date': [ev('a', '水族館', DateTime(2024, 5, 4), time: '13:00')],
    'work': [ev('w', '会議', DateTime(2024, 5, 2))],
  },
);

Future<void> tapKey(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('設定で選んだカレンダーの予定だけを写し、元で直す・消すとアプリの予定も変わる', (t) async {
    final repo = MemoryAppRepository(seededData(withPartner: true));
    final source = calendar();
    final store = MemoryPlanSyncStore();
    await t.pumpWidget(
      testApp(testOverrides(repo: repo, calendar: source, planSync: store)),
    );
    await t.pumpAndSettle();
    // はじめは何も選ばない (写さない)
    expect(repo.data!.plans, isEmpty);

    await openTab(t, '設定');
    expect(find.text('オフ'), findsOneWidget);
    await tapKey(t, 'settings.planSync');
    expect(find.text('仕事'), findsOneWidget);
    await tapKey(t, 'planSync.date');

    final plan = repo.data!.plans.single;
    expect(plan.title, '水族館');
    expect(plan.startTime, '13:00');
    expect(store.state.calendarIds, {'date'});
    expect(find.text('予定を1件追加しました'), findsOneWidget);

    // 元で時刻を変えると、次の同期で変わる
    source.importable['date'] = [
      ev('a', '水族館', DateTime(2024, 5, 4), time: '15:00'),
    ];
    final container = ProviderScope.containerOf(
      t.element(find.byKey(const Key('planSync.date'))),
    );
    await container.read(planSyncProvider.notifier).sync();
    await t.pumpAndSettle();
    expect(repo.data!.plans.single.startTime, '15:00');
    expect(repo.data!.plans.single.id, plan.id);

    // カレンダーから 1 つも読めなかったときは、読み込みの途中かもしれないので消さない
    source.importable['date'] = [];
    await container.read(planSyncProvider.notifier).sync();
    await t.pumpAndSettle();
    expect(repo.data!.plans.single.id, plan.id);

    // 元で消すと (同じカレンダーのほかの予定は読めている)、アプリの予定も消える
    source.importable['date'] = [ev('b', '映画', DateTime(2024, 6, 1))];
    await container.read(planSyncProvider.notifier).sync();
    await t.pumpAndSettle();
    expect(repo.data!.plans.map((p) => p.title), ['映画']);
  });

  testWidgets('チェックを外すと、写した予定は消さずに残し、もう写さない', (t) async {
    final repo = MemoryAppRepository(seededData(withPartner: true));
    final source = calendar();
    final store = MemoryPlanSyncStore(
      const PlanSyncState(calendarIds: {'date'}),
    );
    await t.pumpWidget(
      testApp(testOverrides(repo: repo, calendar: source, planSync: store)),
    );
    await t.pumpAndSettle();
    // 開いたときに写す
    expect(repo.data!.plans.single.title, '水族館');

    await openTab(t, '設定');
    expect(find.text('1つのカレンダー'), findsOneWidget);
    await tapKey(t, 'settings.planSync');
    await tapKey(t, 'planSync.date');
    expect(store.state.calendarIds, isEmpty);
    expect(store.state.links, isEmpty);
    expect(repo.data!.plans.single.title, '水族館');
  });

  testWidgets('アプリで消した予定は、また写さない。同期している予定の詳細には、そう出す', (t) async {
    final repo = MemoryAppRepository(seededData(withPartner: true));
    final store = MemoryPlanSyncStore(
      const PlanSyncState(calendarIds: {'date'}),
    );
    await t.pumpWidget(
      testApp(testOverrides(repo: repo, calendar: calendar(), planSync: store)),
    );
    await t.pumpAndSettle();
    final plan = repo.data!.plans.single;

    await openTab(t, 'カレンダー');
    await tapKey(t, 'calendar.plan.${plan.id}');
    expect(find.byKey(const Key('planDetail.synced')), findsOneWidget);
    await tapKey(t, 'planDetail.more');
    await tapKey(t, 'planDetail.delete');
    // 確かめのダイアログの「削除」
    await t.tap(find.text('削除').last);
    await t.pumpAndSettle();
    expect(repo.data!.plans, isEmpty);

    final container = ProviderScope.containerOf(
      t.element(find.byType(HomeShell)),
    );
    await container.read(planSyncProvider.notifier).sync();
    await t.pumpAndSettle();
    expect(repo.data!.plans, isEmpty);
    expect(store.state.ignored, {'a'});
  });
}
