// 予定と思い出の編集・書きかけの確認 (docs/DESIGN.md「07 カレンダー」「09 思い出の詳細」「書きかけで閉じるとき」)。
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/calendar_tab.dart';
import 'package:odekake_techo/ui/make_memory_screen.dart';
import 'package:odekake_techo/ui/memory_detail_screen.dart';
import 'package:odekake_techo/ui/question_screen.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;
import '../support/finders.dart';

AppData data() => seededData(withPartner: true).copyWith(
  places: [
    Place(
      updatedAt: DateTime(2024, 4, 1),
      id: 'kamakura',
      name: '鎌倉の大仏',
      addedBy: 'you',
      createdAt: DateTime(2024, 4, 1),
      address: '鎌倉市',
    ),
    Place(
      updatedAt: DateTime(2024, 4, 2),
      id: 'enoshima',
      name: '江の島',
      addedBy: 'you',
      createdAt: DateTime(2024, 4, 2),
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
      photos: const ['photos/m1/1.png'],
    ),
  ],
);

Future<void> pickDropdown(WidgetTester t, String key, String item) async {
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.text(item).last);
  await t.pumpAndSettle();
}

/// 1 ピクセルの PNG。
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

void main() {
  group('予定', () {
    testWidgets('カレンダーで予定を押すと詳細が開き、「⋯」の編集から名前・行きたい場所を直せる (相手が作った予定も)', (
      t,
    ) async {
      final repo = MemoryAppRepository(data());
      await t.pumpWidget(testApp(testOverrides(repo: repo)));
      await t.pumpAndSettle();
      await openTab(t, 'カレンダー');
      // 予定の一覧は月の表の下にあるので、見えるところまで送る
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
      await t.ensureVisible(find.byKey(const Key('calendar.plan.p1')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('calendar.plan.p1')));
      await t.pumpAndSettle();
      // 予定の詳細が開き、右上の「⋯」→「編集」でシート
      await t.tap(find.byKey(const Key('planDetail.more')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('planDetail.edit')));
      await t.pumpAndSettle();
      expect(find.text('予定の編集'), findsOneWidget);

      await t.enterText(find.byKey(const Key('plan.title')), '鎌倉');
      await pickPlaces(t, 'plan', ['kamakura']);
      await t.tap(find.byKey(const Key('plan.save')));
      await t.pumpAndSettle();

      final plan = repo.data!.plans.single;
      expect(plan.title, '鎌倉');
      expect(plan.date, DateTime(2024, 5, 1));
      expect(plan.firstPlaceId, 'kamakura');
      // 選んだ場所の住所を引き継ぐ。作った人は変えない
      expect(plan.address, '鎌倉市');
      expect(plan.createdBy, 'you');
    });

    testWidgets('予定に開始時刻を入れられ、外せる。カレンダーの一覧には時刻を出さない (振り返り用)', (t) async {
      final repo = MemoryAppRepository(data());
      await t.pumpWidget(testApp(testOverrides(repo: repo)));
      await t.pumpAndSettle();
      await openTab(t, 'カレンダー');
      await t.tap(find.byKey(const Key('calendar.add')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('plan.title')), '水族館');
      await t.pump();
      expect(find.text('時刻を選ぶ'), findsOneWidget);
      await t.tap(find.byKey(const Key('plan.time')));
      await t.pumpAndSettle();
      // よく使う時刻は押すだけで決まる
      await t.tap(find.byKey(const Key('time.quick.18:00')));
      await t.pumpAndSettle();
      expect(find.text('18:00'), findsOneWidget);
      // 回す欄から選ぶ (はじめは選んでいる時刻。そのまま決める)
      await t.tap(find.byKey(const Key('plan.time')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('time.wheel')), findsOneWidget);
      await t.tap(find.byKey(const Key('time.done')));
      await t.pumpAndSettle();
      expect(find.text('18:00'), findsOneWidget);
      await t.tap(find.byKey(const Key('plan.time')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('time.quick.12:00')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('plan.save')));
      await t.pumpAndSettle();

      final added = repo.data!.plans.firstWhere((p) => p.title == '水族館');
      expect(added.startTime, '12:00');
      final row = find.byKey(Key('calendar.plan.${added.id}'));
      await t.scrollUntilVisible(
        row,
        200,
        scrollable: find
            .descendant(
              of: find.byType(CalendarTab),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      // 一覧は主に振り返りに使うので時刻は出さない (今後の予定はホーム)。名前の位置は時刻のない行とそろう
      final name = find.descendant(of: row, matching: find.text('水族館'));
      expect(
        find.descendant(of: row, matching: find.text('12:00')),
        findsNothing,
      );
      expect(t.getTopLeft(name).dx, t.getTopLeft(find.text('おでかけ')).dx);
      // 同じ日の時刻のない予定 (おでかけ) より上に並ぶ
      expect(
        t.getTopLeft(row).dy,
        lessThan(t.getTopLeft(find.text('おでかけ')).dy),
      );

      // 編集で時刻を外す
      await t.ensureVisible(find.byKey(Key('calendar.plan.${added.id}')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key('calendar.plan.${added.id}')));
      await t.pumpAndSettle();
      // 予定の詳細が開き、右上の「⋯」→「編集」でシート
      await t.tap(find.byKey(const Key('planDetail.more')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('planDetail.edit')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('plan.time.clear')));
      await t.pump();
      await t.tap(find.byKey(const Key('plan.save')));
      await t.pumpAndSettle();
      expect(
        repo.data!.plans.firstWhere((p) => p.id == added.id).startTime,
        isNull,
      );
    });

    testWidgets('追加のシートで行きたい場所を選ぶと、名前が空なら場所の名前を入れる', (t) async {
      final repo = MemoryAppRepository(data());
      await t.pumpWidget(testApp(testOverrides(repo: repo)));
      await t.pumpAndSettle();
      await openTab(t, 'カレンダー');
      await t.tap(find.byKey(const Key('calendar.add')));
      await t.pumpAndSettle();
      expect(find.text('予定の追加'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('plan.date')),
          matching: find.text('5月1日(水)'),
        ),
        findsOneWidget,
      );
      await pickPlaces(t, 'plan', ['kamakura']);
      await t.tap(find.byKey(const Key('plan.save')));
      await t.pumpAndSettle();
      final added = repo.data!.plans.last;
      expect(added.title, '鎌倉の大仏');
      expect(added.firstPlaceId, 'kamakura');
    });

    testWidgets('予定には行きたい場所をいくつでも選べる。選んだ場所はどれも「行く予定」になる', (t) async {
      final repo = MemoryAppRepository(data());
      await t.pumpWidget(testApp(testOverrides(repo: repo)));
      await t.pumpAndSettle();
      await openTab(t, 'カレンダー');
      await t.tap(find.byKey(const Key('calendar.add')));
      await t.pumpAndSettle();
      await pickPlaces(t, 'plan', ['kamakura', 'enoshima']);
      expect(find.byKey(const Key('plan.placeChip.kamakura')), findsOneWidget);
      expect(find.byKey(const Key('plan.placeChip.enoshima')), findsOneWidget);
      // もう一度開くと、選んだ場所にチェックが付いている。押すと外れる
      await pickPlaces(t, 'plan', ['kamakura']);
      expect(find.byKey(const Key('plan.placeChip.kamakura')), findsNothing);
      await pickPlaces(t, 'plan', ['kamakura']);
      await t.tap(find.byKey(const Key('plan.save')));
      await t.pumpAndSettle();
      final added = repo.data!.plans.last;
      expect(added.placeIds, ['enoshima', 'kamakura']);
      // 名前は、はじめに選んだときの最初の場所 (あとから外しても、入れた名前は変えない)
      expect(added.title, '鎌倉の大仏');

      await openTab(t, '行きたい');
      expect(placeStatus('に行く予定'), findsNWidgets(2));
    });

    testWidgets('書きかけで閉じようとしたら聞く。「書き続ける」で残り、「破棄」で閉じる', (t) async {
      final repo = MemoryAppRepository(data());
      await t.pumpWidget(testApp(testOverrides(repo: repo)));
      await t.pumpAndSettle();
      await openTab(t, 'カレンダー');
      await t.tap(find.byKey(const Key('calendar.add')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('plan.title')), '水族館');
      await t.pump();

      await t.tap(find.byKey(const Key('plan.close')));
      await t.pumpAndSettle();
      expect(findDialogTitle('書きかけの内容を破棄しますか？'), findsOneWidget);
      await t.tap(find.byKey(const Key('discard.keep')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('plan.title')), findsOneWidget);

      await t.tap(find.byKey(const Key('plan.close')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('discard.confirm')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('plan.title')), findsNothing);
      expect(repo.data!.plans, hasLength(1));
    });

    testWidgets('何も入れていなければ、聞かずに閉じる', (t) async {
      await t.pumpWidget(
        testApp(testOverrides(repo: MemoryAppRepository(data()))),
      );
      await t.pumpAndSettle();
      await openTab(t, 'カレンダー');
      await t.tap(find.byKey(const Key('calendar.add')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('plan.close')));
      await t.pumpAndSettle();
      expect(findDialogTitle('書きかけの内容を破棄しますか？'), findsNothing);
      expect(find.byKey(const Key('plan.title')), findsNothing);
    });
  });

  group('思い出', () {
    testWidgets('詳細の編集から、名前・行った場所を直せる。写真は編集では出さず、変えない', (t) async {
      final repo = MemoryAppRepository(data());
      await t.pumpWidget(testApp(testOverrides(repo: repo)));
      await t.pumpAndSettle();
      final nav = t.state<NavigatorState>(find.byType(Navigator).first);
      nav.push(
        MaterialPageRoute<void>(
          builder: (_) => const MemoryDetailScreen(memoryId: 'm1'),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('memory.more')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('memory.edit')));
      await t.pumpAndSettle();
      expect(find.text('思い出の編集'), findsOneWidget);
      // 写真は詳細で足し・消すので、編集には出さない (2026-12-16)
      expect(find.byKey(const Key('memory.keptPhoto.0')), findsNothing);
      expect(find.byKey(const Key('memory.addPhotos')), findsNothing);

      await t.enterText(find.byKey(const Key('memory.title')), '花火大会');
      await pickPlaces(t, 'memory', ['kamakura']);
      await t.tap(find.byKey(const Key('memory.save')));
      await t.pumpAndSettle();

      final m = repo.data!.memories.single;
      expect(m.title, '花火大会');
      expect(m.placeIds, ['kamakura']);
      expect(m.photos, ['photos/m1/1.png']);
      expect(m.createdBy, 'you');
      expect(find.byType(MemoryDetailScreen), findsOneWidget);
    });

    testWidgets('行った場所は何か所でも選べ、札の × で外せる。詳細には選んだ場所が並ぶ', (t) async {
      final repo = MemoryAppRepository(data());
      await t.pumpWidget(testApp(testOverrides(repo: repo)));
      await t.pumpAndSettle();
      t
          .state<NavigatorState>(find.byType(Navigator).first)
          .push(
            MaterialPageRoute<void>(
              builder: (_) => const MemoryDetailScreen(memoryId: 'm1'),
            ),
          );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('memory.more')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('memory.edit')));
      await t.pumpAndSettle();

      // シートでまとめて選ぶ
      await pickPlaces(t, 'memory', ['kamakura', 'enoshima']);
      expect(
        find.byKey(const Key('memory.placeChip.kamakura')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('memory.placeChip.enoshima')),
        findsOneWidget,
      );
      // 全部選んでも、地図から足せるので、足すボタンは出す
      expect(find.byKey(const Key('memory.place')), findsOneWidget);

      // 1 つ外す
      await t.tap(
        find.descendant(
          of: find.byKey(const Key('memory.placeChip.kamakura')),
          matching: find.byIcon(Icons.close),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const Key('memory.placeChip.kamakura')), findsNothing);
      await pickPlaces(t, 'memory', ['kamakura']);

      await t.ensureVisible(find.byKey(const Key('memory.save')));
      await t.tap(find.byKey(const Key('memory.save')));
      await t.pumpAndSettle();

      // 選んだ順に残る
      expect(repo.data!.memories.single.placeIds, ['enoshima', 'kamakura']);
      await t.scrollUntilVisible(
        find.byKey(const Key('memory.place.enoshima')),
        200,
        scrollable: find
            .descendant(
              of: find.byType(MemoryDetailScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.byKey(const Key('memory.place.enoshima')), findsOneWidget);
      expect(find.byKey(const Key('memory.place.kamakura')), findsOneWidget);
    });

    testWidgets('行った場所は、地図にピンを立てて名前を付けても足せる (保存したときに行きたい場所にも入る)', (t) async {
      final repo = MemoryAppRepository(data());
      await t.pumpWidget(testApp(testOverrides(repo: repo)));
      await t.pumpAndSettle();
      t
          .state<NavigatorState>(find.byType(Navigator).first)
          .push(
            MaterialPageRoute<void>(
              builder: (_) => const MemoryDetailScreen(memoryId: 'm1'),
            ),
          );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('memory.more')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('memory.edit')));
      await t.pumpAndSettle();

      await t.tap(find.byKey(const Key('memory.place')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('place.pick.map')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('map.tap')));
      await t.pump();
      await t.tap(find.byKey(const Key('mapPick.save')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('place.map.name')), '江の島の灯台');
      await t.tap(find.byKey(const Key('place.map.submit')));
      await t.pumpAndSettle();

      // 札には出るが、思い出を保存するまでは行きたい場所に入れない
      expect(find.widgetWithText(InputChip, '江の島の灯台'), findsOneWidget);
      expect(repo.data!.places.where((p) => p.name == '江の島の灯台'), isEmpty);

      // 場所を選び直しても、地図で足した場所は選んだまま
      await t.tap(find.byKey(const Key('memory.place')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('place.pick.done')));
      await t.pumpAndSettle();
      expect(find.widgetWithText(InputChip, '江の島の灯台'), findsOneWidget);

      await t.ensureVisible(find.byKey(const Key('memory.save')));
      await t.tap(find.byKey(const Key('memory.save')));
      await t.pumpAndSettle();
      final added = repo.data!.places.firstWhere((p) => p.name == '江の島の灯台');
      expect(added.location, fakeMapTapLocation);
      expect(added.tag, isNull);
      expect(repo.data!.memories.single.placeIds, [added.id]);
    });

    testWidgets('行った場所は、地図にピンを立てて名前を付けても足せる をやめると、地図で足した場所は残らない', (t) async {
      final repo = MemoryAppRepository(data());
      await t.pumpWidget(testApp(testOverrides(repo: repo)));
      await t.pumpAndSettle();
      t
          .state<NavigatorState>(find.byType(Navigator).first)
          .push(
            MaterialPageRoute<void>(
              builder: (_) => const MemoryDetailScreen(memoryId: 'm1'),
            ),
          );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('memory.more')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('memory.edit')));
      await t.pumpAndSettle();

      await t.tap(find.byKey(const Key('memory.place')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('place.pick.map')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('map.tap')));
      await t.pump();
      await t.tap(find.byKey(const Key('mapPick.save')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('place.map.name')), '江の島の灯台');
      await t.tap(find.byKey(const Key('place.map.submit')));
      await t.pumpAndSettle();

      expect(find.widgetWithText(InputChip, '江の島の灯台'), findsOneWidget);
      final before = repo.data!.places.length;

      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('discard.confirm')));
      await t.pumpAndSettle();
      expect(repo.data!.places, hasLength(before));
      expect(repo.data!.places.where((p) => p.name == '江の島の灯台'), isEmpty);
    });

    testWidgets('詳細で写真を足すと、名前は写真ごとの ID になり、今の写真と重ならない', (t) async {
      final dir = Directory.systemTemp.createTempSync('picked');
      addTearDown(() => dir.deleteSync(recursive: true));
      final picked = File('${dir.path}/new.png')..writeAsBytesSync(_png);
      final root = Directory.systemTemp.createTempSync('photos');
      addTearDown(() => root.deleteSync(recursive: true));
      final repo = MemoryAppRepository(data());
      await t.pumpWidget(
        testApp(
          testOverrides(
            repo: repo,
            photoRoot: root,
            pickedPhotos: [picked.path],
          ),
        ),
      );
      await t.pumpAndSettle();
      t
          .state<NavigatorState>(find.byType(Navigator).first)
          .push(
            MaterialPageRoute<void>(
              builder: (_) => const MemoryDetailScreen(memoryId: 'm1'),
            ),
          );
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.byKey(const Key('memory.addPhoto')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await t.tap(find.byKey(const Key('memory.addPhoto')));
      // 写真のコピーは実際のファイル操作なので、待つ・描き直すをくり返して終わらせる
      // (負荷が高いと遅れるので、決まった回数ではなく、写真が入れ替わるまで待つ)
      for (var i = 0; i < 100; i++) {
        if (repo.data!.memories.single.photos.length == 2) break;
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await t.pump();
      }
      await t.pumpAndSettle();

      // 名前は写真ごとの ID なので、今の写真とも、相手が足した写真とも重ならない
      final photos = repo.data!.memories.single.photos;
      expect(photos.first, 'photos/m1/1.png');
      final added = photos.last;
      expect(added, matches(RegExp(r'^photos/m1/[a-z0-9]{20}\.png$')));
      expect(File('${root.path}/$added').existsSync(), isTrue);
    });

    testWidgets('思い出にする画面で書きかけのまま戻ると聞き、「破棄」で閉じる', (t) async {
      final repo = MemoryAppRepository(data());
      await t.pumpWidget(testApp(testOverrides(repo: repo)));
      await t.pumpAndSettle();
      await openTab(t, 'アルバム');
      await t.tap(find.byKey(const Key('memories.add')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('memory.title')), '書いている途中');
      await t.pump();

      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byType(MakeMemoryScreen), findsOneWidget);
      expect(findDialogTitle('書きかけの内容を破棄しますか？'), findsOneWidget);
      await t.tap(find.byKey(const Key('discard.confirm')));
      await t.pumpAndSettle();
      expect(find.byType(MakeMemoryScreen), findsNothing);
      expect(repo.data!.memories, hasLength(1));
    });
  });

  testWidgets('今日の質問の答えを書きかけで戻ると聞く', (t) async {
    await t.pumpWidget(
      testApp(testOverrides(repo: MemoryAppRepository(data()))),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('question.answer')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('question.field')), '白浜');
    await t.pump();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byType(AnswerScreen), findsOneWidget);
    expect(findDialogTitle('書きかけの内容を破棄しますか？'), findsOneWidget);
  });
}

/// 行きたい一覧の行全体を読み上げるときに、日付と予定の状態も含める。
Finder placeStatus(String text) =>
    find.bySemanticsLabel(RegExp(RegExp.escape(text)));
