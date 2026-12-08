// 03 保存シート: タグを選ばなくても保存できる。同じ場所がもうあれば聞く。書きかけで閉じようとしたら聞く。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;
import '../support/finders.dart';

AppData data() => seededData(withPartner: true).copyWith(
  places: [
    Place(
      updatedAt: DateTime(2024, 4, 1),
      id: 'cafe',
      name: '海辺のカフェ',
      tag: PlaceTag.food,
      addedBy: 'you',
      createdAt: DateTime(2024, 4, 1),
    ),
  ],
);

Future<MemoryAppRepository> openSheet(WidgetTester t) async {
  final repo = MemoryAppRepository(data());
  await t.pumpWidget(testApp(testOverrides(repo: repo)));
  await t.pumpAndSettle();
  await openTab(t, '行きたい');
  await t.tap(find.byKey(const Key('places.add')));
  await t.pumpAndSettle();
  return repo;
}

ButtonStyleButton submit(WidgetTester t) => t.widget<ButtonStyleButton>(
  find.descendant(
    of: find.byKey(const Key('save.submit')),
    matching: find.byType(FilledButton),
  ),
);

void main() {
  testWidgets('名前だけで保存すると、タグはなし (任意)', (t) async {
    final repo = await openSheet(t);
    expect(submit(t).onPressed, isNull);
    await t.enterText(find.byKey(const Key('save.name')), '代々木公園');
    await t.pump();
    await t.tap(find.byKey(const Key('save.submit')));
    await t.pumpAndSettle();
    expect(repo.data!.places.singleWhere((p) => p.name == '代々木公園').tag, isNull);
  });

  testWidgets('タグの札は 5 つ (「その他」はない)。小さな札が 1 行に並ぶ', (t) async {
    await openSheet(t);
    Offset at(String name) => t.getCenter(find.byKey(Key('save.tag.$name')));
    for (final name in ['food', 'shop', 'sightseeing', 'nature', 'trip']) {
      expect(find.byKey(Key('save.tag.$name')), findsOneWidget);
    }
    expect(find.byKey(const Key('save.tag.other')), findsNothing);
    expect(find.text('その他'), findsNothing);
    // 5 つとも同じ段 (縦の位置がそろう)
    for (final name in ['shop', 'sightseeing', 'nature', 'trip']) {
      expect(at(name).dy, at('food').dy);
    }
  });

  testWidgets('タグの札を押すと選び、もう一度押すと外れる。選んだタグで保存する', (t) async {
    final repo = await openSheet(t);
    FilterChip chip(String name) =>
        t.widget<FilterChip>(find.byKey(Key('save.tag.$name')));
    // はじめは、どれも選んでいない
    expect(chip('food').selected, isFalse);
    await t.tap(find.byKey(const Key('save.tag.food')));
    await t.pump();
    expect(chip('food').selected, isTrue);
    await t.tap(find.byKey(const Key('save.tag.nature')));
    await t.pump();
    expect(chip('food').selected, isFalse);
    expect(chip('nature').selected, isTrue);
    await t.tap(find.byKey(const Key('save.tag.nature')));
    await t.pump();
    expect(chip('nature').selected, isFalse);

    await t.tap(find.byKey(const Key('save.tag.food')));
    await t.enterText(find.byKey(const Key('save.name')), '代々木公園');
    await t.pump();
    await t.tap(find.byKey(const Key('save.submit')));
    await t.pumpAndSettle();
    expect(
      repo.data!.places.singleWhere((p) => p.name == '代々木公園').tag,
      PlaceTag.food,
    );
  });

  testWidgets('同じ名前の場所がもうあれば聞く。「やめる」なら保存せず、「保存」なら 2 つにする', (t) async {
    final repo = await openSheet(t);
    await t.enterText(find.byKey(const Key('save.name')), '海辺のカフェ ');
    await t.tap(find.byKey(const Key('save.tag.food')));
    await t.pump();

    await t.tap(find.byKey(const Key('save.submit')));
    await t.pumpAndSettle();
    expect(find.text('同じ場所の保存'), findsOneWidget);
    await t.tap(find.byKey(const Key('save.duplicate.cancel')));
    await t.pumpAndSettle();
    expect(repo.data!.places, hasLength(1));
    expect(find.byKey(const Key('save.name')), findsOneWidget);

    await t.tap(find.byKey(const Key('save.submit')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('save.duplicate.save')));
    await t.pumpAndSettle();
    expect(repo.data!.places, hasLength(2));
    expect(find.byKey(const Key('save.name')), findsNothing);
  });

  testWidgets('書きかけで閉じるボタンを押すと聞き、「破棄」で閉じる', (t) async {
    final repo = await openSheet(t);
    await t.enterText(find.byKey(const Key('save.name')), '代々木公園');
    await t.pump();
    await t.tap(find.byKey(const Key('save.close')));
    await t.pumpAndSettle();
    expect(findDialogTitle('書きかけの内容を破棄しますか？'), findsOneWidget);
    await t.tap(find.byKey(const Key('discard.confirm')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('save.name')), findsNothing);
    expect(repo.data!.places, hasLength(1));
  });
}
