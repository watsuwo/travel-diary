// 行きたい場所を消す確認。予定に入れている場所なら、予定は残ることも書く (場所と一緒に消えるのか分からないので)。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

Plan plan(String id, DateTime date) => Plan(
  id: id,
  title: '箱根',
  date: date,
  createdBy: 'me',
  createdAt: DateTime(2024, 4, 1),
  updatedAt: DateTime(2024, 4, 1),
  placeIds: const ['hakone'],
);

void main() {
  final hakone = Place(
    id: 'hakone',
    name: '箱根 温泉',
    tag: PlaceTag.trip,
    addedBy: 'me',
    createdAt: DateTime(2024, 4, 1),
    updatedAt: DateTime(2024, 4, 1),
  );

  Future<MemoryAppRepository> openDelete(
    WidgetTester t,
    List<Plan> plans,
  ) async {
    final repo = MemoryAppRepository(
      seededData().copyWith(places: [hakone], plans: plans),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    await t.tap(find.text('箱根 温泉'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('place.more')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('place.delete')));
    await t.pumpAndSettle();
    return repo;
  }

  testWidgets('予定に入れていない場所は、これまでどおりの確認', (t) async {
    await openDelete(t, []);
    expect(find.text('相手の一覧からも消え、元に戻せません。'), findsOneWidget);
  });

  testWidgets('予定が 1 つなら、その日の予定は残ると書く。消しても予定は残る', (t) async {
    final repo = await openDelete(t, [plan('p1', DateTime(2024, 5, 4))]);
    expect(find.text('相手の一覧からも消え、元に戻せません。5月4日(土)の予定は残ります。'), findsOneWidget);
    await t.tap(find.widgetWithText(OutlinedButton, '削除'));
    await t.pumpAndSettle();
    expect(repo.data!.places, isEmpty);
    expect(repo.data!.plans, hasLength(1));
  });

  testWidgets('予定が 2 つ以上なら、件数で書く', (t) async {
    await openDelete(t, [
      plan('p1', DateTime(2024, 5, 4)),
      plan('p2', DateTime(2024, 3, 2)),
    ]);
    expect(find.text('相手の一覧からも消え、元に戻せません。この場所を入れた予定2件は残ります。'), findsOneWidget);
  });
}
