// まだ何もない画面 (docs/DESIGN.md「空の画面」): 説明の直下に、押すところを置く。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/ui/make_memory_screen.dart';
import 'package:odekake_techo/ui/app_mark.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

void main() {
  testWidgets('場所と思い出が空のときは本文だけにふたりを表示する', (t) async {
    t.view.physicalSize = const Size(390, 844) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      testApp(
        testOverrides(repo: MemoryAppRepository(seededData(withPartner: true))),
      ),
    );
    await t.pumpAndSettle();
    for (final label in ['行きたい', 'アルバム']) {
      await openTab(t, label);
      expect(find.byType(WalkingPair), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(WavePanel),
          matching: find.byType(WalkingPair),
        ),
        findsNothing,
      );
    }
  });

  testWidgets('行きたいが空のとき、説明の直下の「場所を保存」で保存シートを開ける。共有のしかたも残す', (t) async {
    await t.pumpWidget(
      testApp(
        testOverrides(repo: MemoryAppRepository(seededData(withPartner: true))),
      ),
    );
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    expect(find.text('行きたい場所はまだありません。'), findsOneWidget);
    expect(find.byKey(const Key('places.howToShare')), findsOneWidget);
    // 説明のすぐ下に主な操作がある (離れていない)
    final text = t.getBottomLeft(
      find.text('Instagram や Google マップで見つけた場所を共有すると、ここに入ります。'),
    );
    final button = t.getTopLeft(find.byKey(const Key('places.add')));
    expect(button.dy - text.dy, lessThan(48));
    expect(find.byType(FloatingActionButton), findsNothing);
    await t.tap(find.byKey(const Key('places.add')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('save.name')), findsOneWidget);
  });

  testWidgets('思い出が空のとき、説明の直下の「思い出を追加」で思い出にする画面を開ける', (t) async {
    await t.pumpWidget(
      testApp(
        testOverrides(repo: MemoryAppRepository(seededData(withPartner: true))),
      ),
    );
    await t.pumpAndSettle();
    await openTab(t, 'アルバム');
    expect(find.text('まだ思い出はありません。'), findsOneWidget);
    expect(find.text('おでかけを、写真といっしょに残せます。'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    await t.tap(find.byKey(const Key('memories.add')));
    await t.pumpAndSettle();
    expect(find.byType(MakeMemoryScreen), findsOneWidget);
  });

  testWidgets('ペアを解除したあとは、新しく足せないので「場所を保存」「思い出を追加」を出さない', (t) async {
    final d = seededData(withPartner: true);
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: MemoryAppRepository(
            d.copyWith(
              pair: d.pair!.unpair(by: 'you', at: fixedToday),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    expect(find.byKey(const Key('places.add')), findsNothing);
    expect(find.byKey(const Key('places.howToShare')), findsOneWidget);
    await openTab(t, 'アルバム');
    expect(find.byKey(const Key('memories.add')), findsNothing);
  });
}
