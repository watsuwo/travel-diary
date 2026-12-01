// 03 保存シート: タグは選ぶまで保存できない。同じ場所がもうあれば聞く。書きかけで閉じようとしたら聞く。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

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

ButtonStyleButton submit(WidgetTester t) =>
    t.widget<ButtonStyleButton>(find.byKey(const Key('save.submit')));

void main() {
  testWidgets('タグは、はじめは選ばれておらず、選ぶまで保存できない', (t) async {
    await openSheet(t);
    await t.enterText(find.byKey(const Key('save.name')), '代々木公園');
    await t.pump();
    expect(find.text('タグを選んでください。'), findsOneWidget);
    expect(submit(t).onPressed, isNull);
    await t.tap(find.byKey(const Key('save.tag.other')));
    await t.pump();
    expect(find.text('タグを選んでください。'), findsNothing);
    expect(submit(t).onPressed, isNotNull);
  });

  testWidgets('タグの札は 6 つで、3 つずつ 2 段に並ぶ', (t) async {
    await openSheet(t);
    Offset at(String name) => t.getCenter(find.byKey(Key('save.tag.$name')));
    for (final name in [
      'food',
      'shop',
      'sightseeing',
      'nature',
      'trip',
      'other',
    ]) {
      expect(find.byKey(Key('save.tag.$name')), findsOneWidget);
    }
    // 1 段目 (ご飯・お店・観光) と 2 段目 (自然・旅行・その他) で、縦の位置がそろう
    expect(at('food').dy, at('shop').dy);
    expect(at('shop').dy, at('sightseeing').dy);
    expect(at('nature').dy, at('trip').dy);
    expect(at('trip').dy, at('other').dy);
    expect(at('nature').dy, greaterThan(at('food').dy));
    expect(at('nature').dx, at('food').dx);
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
    expect(find.text('書きかけの内容を破棄しますか？'), findsOneWidget);
    await t.tap(find.byKey(const Key('discard.confirm')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('save.name')), findsNothing);
    expect(repo.data!.places, hasLength(1));
  });
}
