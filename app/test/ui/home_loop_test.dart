// ホームで、思い出にする・写真を足す・懐かしむの流れを回す (docs/DESIGN.md「02 ホーム: 思い出の輪」)。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/hint_store.dart';
import 'package:odekake_techo/domain/models.dart';

import '../support/fakes.dart';

void main() {
  testWidgets('おでかけの直後は面に「思い出にする」を出し、「行かなかった」を押すともう出さない', (t) async {
    final hints = MemoryHintStore();
    final repo = MemoryAppRepository(
      seededData(withPartner: true).copyWith(
        plans: [
          Plan(
            createdAt: DateTime(2024),
            updatedAt: DateTime(2024),
            id: 'p',
            title: '水族館',
            date: DateTime(2024, 4, 28),
            createdBy: 'me',
          ),
        ],
      ),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo, hints: hints)));
    await t.pumpAndSettle();
    // 4/28 は 3 日前なので、いちばん上の面に出す
    expect(find.byKey(const Key('home.justWent')), findsOneWidget);
    expect(find.text('4月28日(日)のおでかけ'), findsOneWidget);

    await t.tap(find.byKey(const Key('home.skipMemory.p')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.justWent')), findsNothing);
    expect(find.byKey(const Key('home.makeMemory.p')), findsNothing);
    // 端末の記録ではなく予定に書く (相手の端末にも出す)
    expect(hints.dismissed, isNot(contains('skipMemory.p')));
    // 予定は消さない
    expect(repo.data!.plans.single.skipped, isTrue);
  });

  testWidgets('前の版でこの端末だけに記録した「行かなかった」は、予定に書き写す', (t) async {
    final hints = MemoryHintStore()..dismissed.add('skipMemory.p');
    final repo = MemoryAppRepository(
      seededData(withPartner: true).copyWith(
        plans: [
          Plan(
            createdAt: DateTime(2024),
            updatedAt: DateTime(2024),
            id: 'p',
            title: '水族館',
            date: DateTime(2024, 4, 28),
            createdBy: 'me',
          ),
        ],
      ),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo, hints: hints)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.justWent')), findsNothing);
    expect(repo.data!.plans.single.skipped, isTrue);
  });

  testWidgets('相手が残した思い出には「あなたの写真も足す？」を出し、閉じたら出さない', (t) async {
    final hints = MemoryHintStore();
    final repo = MemoryAppRepository(
      seededData(withPartner: true).copyWith(
        memories: [
          Memory(
            createdAt: DateTime(2024, 4, 30),
            updatedAt: DateTime(2024),
            id: 'm',
            title: '花火',
            date: DateTime(2024, 4, 30),
            createdBy: 'you',
          ),
          Memory(
            createdAt: DateTime(2024, 4, 30),
            updatedAt: DateTime(2024),
            id: 'mine',
            title: '自分の',
            date: DateTime(2024, 4, 30),
            createdBy: 'me',
          ),
        ],
      ),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo, hints: hints)));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.byKey(const Key('home.addPhotos.m')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('home.addPhotos.m')), findsOneWidget);
    expect(find.text('「花火」に、あなたの写真も足す？'), findsOneWidget);
    expect(find.byKey(const Key('home.addPhotos.mine')), findsNothing);

    // 行が画面の下の端にかからないよう、もう少し送る
    await t.drag(find.byType(Scrollable).first, const Offset(0, -200));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('home.addPhotos.close.m')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.addPhotos.m')), findsNothing);
    expect(hints.dismissed, contains('addPhotos.m'));
  });

  testWidgets('1 か月前の今日の思い出を出す。懐かしむ思い出がない日は「思い出から」を出す', (t) async {
    // 今日は 2024-05-01
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: MemoryAppRepository(
            seededData(withPartner: true).copyWith(
              memories: [
                Memory(
                  createdAt: DateTime(2024),
                  updatedAt: DateTime(2024),
                  id: 'a',
                  title: '桜',
                  date: DateTime(2024, 4, 1),
                  createdBy: 'me',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.byKey(const Key('home.lookBack.a')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('1か月前の今日'), findsOneWidget);
    expect(find.byKey(const Key('home.ofTheDay')), findsNothing);
  });

  testWidgets('懐かしむ思い出がない日は、前の思い出から 1 つ出す', (t) async {
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: MemoryAppRepository(
            seededData(withPartner: true).copyWith(
              memories: [
                Memory(
                  createdAt: DateTime(2024),
                  updatedAt: DateTime(2024),
                  id: 'b',
                  title: '海',
                  date: DateTime(2024, 3, 10),
                  createdBy: 'me',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.byKey(const Key('home.ofTheDay')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('思い出から'), findsOneWidget);
  });
}
