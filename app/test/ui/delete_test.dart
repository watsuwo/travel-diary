// 削除の操作 (行きたい場所・予定・思い出・記念日)。確認で「やめる」なら残り、「削除」なら消える。
// 一覧の行の長押しからも、同じ確認を出して消せる (2026-12-11)。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/calendar_tab.dart';
import 'package:odekake_techo/ui/memory_detail_screen.dart';
import 'package:odekake_techo/ui/place_detail_screen.dart';
import 'package:odekake_techo/ui/plan_detail_screen.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

AppData data() => seededData(withPartner: true).copyWith(
  places: [
    Place(
      updatedAt: DateTime(2024, 4, 1),
      id: 'kamakura',
      name: '鎌倉の大仏',
      addedBy: 'you',
      createdAt: DateTime(2024, 4, 1),
    ),
  ],
  plans: [
    Plan(
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      id: 'p1',
      title: 'おでかけ',
      date: DateTime(2024, 5, 1),
      createdBy: 'you',
    ),
  ],
  memories: [
    Memory(
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      id: 'm1',
      title: '花火',
      date: DateTime(2024, 4, 20),
      createdBy: 'you',
    ),
  ],
  specialDays: [
    SpecialDay(
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      id: 'sd1',
      kind: SpecialDayKind.other,
      title: '初めて会った日',
      date: DateTime(2023, 12, 24),
      createdBy: 'you',
    ),
  ],
);

void main() {
  Future<MemoryAppRepository> open(WidgetTester t, Widget screen) async {
    final repo = MemoryAppRepository(data());
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    t
        .state<NavigatorState>(find.byType(Navigator).first)
        .push(MaterialPageRoute<void>(builder: (_) => screen));
    await t.pumpAndSettle();
    return repo;
  }

  /// 削除のボタンを押し、確認で [confirm] ならそれを押す。
  Future<void> deleteVia(
    WidgetTester t, {
    required bool confirm,
    Finder? deleteAction,
  }) async {
    final button = deleteAction ?? find.byTooltip('削除');
    await t.ensureVisible(button);
    await t.pumpAndSettle();
    await t.tap(button);
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await t.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(confirm ? '削除' : 'やめる'),
      ),
    );
    await t.pumpAndSettle();
    // 思い出は写真のフォルダも消す (実際のファイル操作なので、待ってから描き直す)
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await t.pumpAndSettle();
  }

  testWidgets('行きたい場所: やめるなら残り、削除すると消えて詳細が閉じる', (t) async {
    final repo = await open(t, const PlaceDetailScreen(placeId: 'kamakura'));
    // 思い出の詳細と同じく、右上の「⋯」から
    await t.tap(find.byKey(const Key('place.more')));
    await t.pumpAndSettle();
    await deleteVia(
      t,
      confirm: false,
      deleteAction: find.byKey(const Key('place.delete')),
    );
    expect(repo.data!.places, hasLength(1));
    expect(find.byType(PlaceDetailScreen), findsOneWidget);

    await t.tap(find.byKey(const Key('place.more')));
    await t.pumpAndSettle();
    await deleteVia(
      t,
      confirm: true,
      deleteAction: find.byKey(const Key('place.delete')),
    );
    expect(repo.data!.places, isEmpty);
    expect(find.byType(PlaceDetailScreen), findsNothing);
  });

  testWidgets('思い出: やめるなら残り、削除すると消えて詳細が閉じる', (t) async {
    final repo = await open(t, const MemoryDetailScreen(memoryId: 'm1'));
    await t.tap(find.byKey(const Key('memory.more')));
    await t.pumpAndSettle();
    await deleteVia(
      t,
      confirm: false,
      deleteAction: find.byKey(const Key('memory.delete')),
    );
    expect(repo.data!.memories, hasLength(1));

    await t.tap(find.byKey(const Key('memory.more')));
    await t.pumpAndSettle();
    await deleteVia(
      t,
      confirm: true,
      deleteAction: find.byKey(const Key('memory.delete')),
    );
    expect(repo.data!.memories, isEmpty);
    expect(find.byType(MemoryDetailScreen), findsNothing);
  });

  testWidgets('予定: カレンダーから開いた詳細の「⋯」で、やめるなら残り、削除すると消えて詳細が閉じる', (t) async {
    final repo = MemoryAppRepository(data());
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');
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
    // 予定の詳細を開き、右上の「⋯」から消す (カレンダーの行には置かない)
    Future<void> openSheet() async {
      await t.ensureVisible(find.byKey(const Key('calendar.plan.p1')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('calendar.plan.p1')));
      await t.pumpAndSettle();
    }

    Future<void> tapDelete() async {
      await t.tap(find.byKey(const Key('planDetail.more')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('planDetail.delete')));
    }

    await openSheet();
    await tapDelete();
    await t.pumpAndSettle();
    await t.tap(find.text('やめる'));
    await t.pumpAndSettle();
    expect(repo.data!.plans, hasLength(1));
    // やめたら、詳細は開いたまま
    expect(find.byType(PlanDetailScreen), findsOneWidget);

    await tapDelete();
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(OutlinedButton, '削除'));
    await t.pumpAndSettle();
    expect(repo.data!.plans, isEmpty);
    expect(find.byType(PlanDetailScreen), findsNothing);
  });

  /// 一覧で [row] を長押しし、確認で [confirm] ならそれを押す。
  Future<void> longPressDelete(
    WidgetTester t,
    Finder row, {
    required bool confirm,
  }) async {
    await t.ensureVisible(row);
    await t.pumpAndSettle();
    await t.longPress(row);
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await t.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(confirm ? '削除' : 'やめる'),
      ),
    );
    await t.pumpAndSettle();
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await t.pumpAndSettle();
  }

  testWidgets('長押し: 行きたいの一覧の行から、確かめてから消せる', (t) async {
    final repo = MemoryAppRepository(data());
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    final row = find.text('鎌倉の大仏');
    await longPressDelete(t, row, confirm: false);
    expect(repo.data!.places, hasLength(1));
    await longPressDelete(t, row, confirm: true);
    expect(repo.data!.places, isEmpty);
    // 詳細の画面は開かない
    expect(find.byType(PlaceDetailScreen), findsNothing);
  });

  testWidgets('長押し: カレンダーの一覧の予定を、確かめてから消せる', (t) async {
    final repo = MemoryAppRepository(data());
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');
    final plan = find.byKey(const Key('calendar.plan.p1'));
    await t.scrollUntilVisible(
      plan,
      200,
      scrollable: find
          .descendant(
            of: find.byType(CalendarTab),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await longPressDelete(t, plan, confirm: true);
    expect(repo.data!.plans, isEmpty);
    // 予定の詳細は開かない
    expect(find.byType(PlanDetailScreen), findsNothing);
  });

  testWidgets('長押し: 思い出のタイムラインから、確かめてから消せる', (t) async {
    final repo = MemoryAppRepository(data());
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, 'アルバム');
    await longPressDelete(
      t,
      find.byKey(const Key('memories.ticket.m1')),
      confirm: true,
    );
    expect(repo.data!.memories, isEmpty);
    expect(find.byType(MemoryDetailScreen), findsNothing);
  });
}
