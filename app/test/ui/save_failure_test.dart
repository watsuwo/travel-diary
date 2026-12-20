// 保存に失敗したとき (写真を写せない・端末に書けないなど) は、画面を閉じずに知らせ、
// 保存のボタンをもう一度押せるようにする (押せないまま止まらない)。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/make_memory_screen.dart';
import 'package:odekake_techo/ui/plan_sheet.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

/// [failures] 回だけ、予定・思い出の追加に失敗する。
class _FlakyRepository extends MemoryAppRepository {
  _FlakyRepository(super.data);

  var failures = 1;

  void _maybeFail() {
    if (failures > 0) {
      failures--;
      throw StateError('書けない');
    }
  }

  @override
  Future<void> addPlan(Plan plan) async {
    _maybeFail();
    await super.addPlan(plan);
  }

  @override
  Future<void> addMemory(Memory memory) async {
    _maybeFail();
    await super.addMemory(memory);
  }
}

bool _enabled(WidgetTester t, String key) =>
    t
        .widget<ButtonStyleButton>(
          find.descendant(
            of: find.byKey(Key(key)),
            matching: find.byType(FilledButton),
          ),
        )
        .onPressed !=
    null;

void main() {
  testWidgets('予定: 保存に失敗したら知らせ、もう一度押して保存できる', (t) async {
    final repo = _FlakyRepository(seededData());
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');
    await t.tap(find.byType(FloatingActionButton));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('plan.title')), '鎌倉');
    await t.pump();

    await t.tap(find.byKey(const Key('plan.save')));
    await t.pumpAndSettle();
    expect(find.byType(PlanSheet), findsOneWidget);
    expect(find.text('保存できませんでした。もう一度試してください。'), findsOneWidget);
    expect(_enabled(t, 'plan.save'), isTrue);

    await t.tap(find.byKey(const Key('plan.save')));
    await t.pumpAndSettle();
    expect(find.byType(PlanSheet), findsNothing);
    expect(repo.data!.plans.map((p) => p.title), contains('鎌倉'));
  });

  testWidgets('思い出: 保存に失敗したら知らせ、もう一度押して保存できる', (t) async {
    final repo = _FlakyRepository(seededData());
    final before = seededData().memories.length;
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, 'アルバム');
    await t.tap(find.byKey(const Key('memories.add')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('memory.title')), '海');
    await t.pump();

    await t.tap(find.byKey(const Key('memory.save')));
    await t.pumpAndSettle();
    expect(find.byType(MakeMemoryScreen), findsOneWidget);
    expect(find.text('保存できませんでした。もう一度試してください。'), findsOneWidget);
    expect(_enabled(t, 'memory.save'), isTrue);

    await t.tap(find.byKey(const Key('memory.save')));
    await t.pumpAndSettle();
    expect(find.byType(MakeMemoryScreen), findsNothing);
    expect(repo.data!.memories, hasLength(before + 1));
  });
}
