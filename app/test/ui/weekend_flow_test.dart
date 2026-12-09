// 週末の案の画面 (docs/DESIGN.md の「週末の案」): ホームのカード・12 週末の案・13 週末の案の設定・予定の詳しい画面。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/hint_store.dart';
import 'package:odekake_techo/data/weekend_service.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/weekend.dart';
import 'package:odekake_techo/ui/plan_detail_screen.dart';
import 'package:odekake_techo/ui/weekend_screen.dart';
import 'package:odekake_techo/ui/weekend_settings_screen.dart';

import '../domain/weekend_test.dart' show suggestionJson;
import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

final settings = WeekendSettings(
  active: true,
  stationId: 'kiyosumi',
  stationName: '清澄白河',
  genres: {
    'me': [Genre.art],
  },
);

WeekendSuggestion suggestion({int skipCount = 0}) => WeekendSuggestion.tryParse(
  '2024-05-04',
  suggestionJson(skipCount: skipCount),
)!;

Future<FakeWeekendService> open(
  WidgetTester t, {
  WeekendState state = const WeekendState(),
  AppData? data,
  List<Station> stations = const [],
  MemoryHintStore? hints,
}) async {
  final service = FakeWeekendService(state: state, stations: stations);
  await t.pumpWidget(
    testApp(
      testOverrides(
        repo: MemoryAppRepository(data ?? seededData(withPartner: true)),
        weekend: service,
        hints: hints,
      ),
    ),
  );
  await t.pumpAndSettle();
  return service;
}

void main() {
  group('ホームのカード', () {
    testWidgets('まだ設定していなければ「週末の案を受け取る」。「あとで」で閉じたら 7 日は出さない', (t) async {
      final hints = MemoryHintStore();
      await open(t, hints: hints);
      expect(find.text('週末の案を受け取る'), findsOneWidget);
      await t.tap(find.byKey(const Key('home.weekendIntro.later')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('home.weekendIntro')), findsNothing);
      expect(hints.snoozes('weekendIntro').count, 1);
    });

    testWidgets('相手が加わる前・週末の案を使えない版では出さない', (t) async {
      await open(t, data: seededData());
      expect(find.byKey(const Key('home.weekendIntro')), findsNothing);

      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        testApp(
          testOverrides(
            repo: MemoryAppRepository(seededData(withPartner: true)),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const Key('home.weekendIntro')), findsNothing);
    });

    testWidgets('「はじめる」で設定を開き、駅を探して選び、好きな過ごし方は 3 つまで選んで保存する', (t) async {
      final service = await open(
        t,
        stations: const [
          Station(
            id: 'kiyosumi',
            name: '清澄白河',
            kana: 'きよすみしらかわ',
            regionId: 'tokyo',
          ),
          Station(id: 'kyoto', name: '京都', kana: 'きょうと', regionId: 'kansai'),
        ],
      );
      await t.tap(find.byKey(const Key('home.weekendIntro.start')));
      await t.pumpAndSettle();
      expect(find.byType(WeekendSettingsScreen), findsOneWidget);
      final save = find.byKey(const Key('weekendSettings.save'));
      expect(
        t.widget<FilledButton>(save).onPressed,
        isNull,
        reason: '駅を選ぶまで保存できない',
      );

      // 東京のまわりでない駅は、選べるが案は出ないことを伝える
      await t.enterText(find.byKey(const Key('weekendSettings.station')), '京');
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.byKey(const Key('weekendSettings.result.kyoto')));
      await t.pumpAndSettle();
      expect(
        find.byKey(const Key('weekendSettings.notServed')),
        findsOneWidget,
      );

      // 文字を変えたら選択を外す
      await t.enterText(
        find.byKey(const Key('weekendSettings.station')),
        'きよすみ',
      );
      await t.pump(const Duration(milliseconds: 400));
      expect(t.widget<FilledButton>(save).onPressed, isNull);
      await t.tap(find.byKey(const Key('weekendSettings.result.kiyosumi')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('weekendSettings.notServed')), findsNothing);

      for (final g in ['cafe', 'art', 'nature']) {
        await t.tap(find.byKey(Key('weekendSettings.genre.$g')));
        await t.pump();
      }
      final music = find.byKey(const Key('weekendSettings.genre.music'));
      expect(t.widget<FilterChip>(music).onSelected, isNull, reason: '3 つまで');

      await t.ensureVisible(save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(service.saved.single.stationId, 'kiyosumi');
      expect(service.saved.single.genres, [
        Genre.cafe,
        Genre.art,
        Genre.nature,
      ]);
      expect(find.text('設定を保存しました'), findsOneWidget);
      expect(
        find.byType(WeekendSettingsScreen),
        findsNothing,
        reason: 'ホームに戻る',
      );
    });

    testWidgets('案があれば ②。案を見ずに「この案で行く」を押せ、「予定に入れました」と知らせる', (t) async {
      final service = await open(
        t,
        state: WeekendState(settings: settings, suggestion: suggestion()),
      );
      expect(find.text('清澄白河でアートとコーヒーの午後'), findsOneWidget);
      expect(find.text('13:00 珈琲 汐見 ほか1か所'), findsOneWidget);
      await t.tap(find.byKey(const Key('weekend.accept')));
      await t.pumpAndSettle();
      expect(service.accepted, ['2024-05-04']);
      expect(find.text('予定に入れました'), findsOneWidget);
    });

    testWidgets('相手だけが好きな過ごし方を選んでいたら、選ぶように 1 行足す', (t) async {
      await open(
        t,
        state: WeekendState(
          settings: WeekendSettings(
            active: true,
            stationId: 'kiyosumi',
            stationName: '清澄白河',
            genres: {
              'you': [Genre.food],
            },
          ),
          suggestion: suggestion(),
        ),
      );
      expect(find.byKey(const Key('home.weekend.askGenres')), findsOneWidget);
      await t.scrollUntilVisible(
        find.text('選ぶ').hitTestable(),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      await t.tap(find.text('選ぶ'));
      await t.pumpAndSettle();
      expect(find.byType(WeekendSettingsScreen), findsOneWidget);
      // 駅は保存してあるものが入っている
      expect(find.text('清澄白河'), findsOneWidget);
    });
  });

  group('12 週末の案', () {
    Future<FakeWeekendService> openScreen(
      WidgetTester t, {
      int skipCount = 0,
    }) async {
      final service = await open(
        t,
        state: WeekendState(
          settings: settings,
          suggestion: suggestion(skipCount: skipCount),
        ),
        data: seededData(withPartner: true).copyWith(
          places: [
            Place(
              updatedAt: DateTime(2024, 4, 20),
              id: 'museum',
              name: '紙と光',
              addedBy: 'you',
              createdAt: DateTime(2024, 4, 20),
            ),
          ],
        ),
      );
      await t.tap(find.byKey(const Key('home.weekend.open')));
      await t.pumpAndSettle();
      return service;
    }

    testWidgets('タイムライン・なぜ今・予算を出し、行きたい場所から来た場所にハートを付ける', (t) async {
      await openScreen(t);
      expect(find.byType(WeekendScreen), findsOneWidget);
      expect(find.text('5月4日(土) 晴れ'), findsOneWidget);
      expect(find.text('珈琲 汐見'), findsOneWidget);
      expect(find.text('徒歩8分'), findsOneWidget);
      expect(find.text('企画展が今週末で終わる'), findsOneWidget);
      expect(find.text('入場料 1人1,200円'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('行きたい場所')), findsOneWidget);
      // どの場所の行も、押すとシートが開くと分かる「›」を右端に付ける。ハートは名前のそば (押せない印)
      final rows = find.byWidgetPredicate(
        (w) => w.key.toString().startsWith("[<'timeline.stop."),
      );
      expect(rows, findsWidgets);
      expect(
        find.descendant(of: rows, matching: find.byIcon(Icons.chevron_right)),
        findsNWidgets(rows.evaluate().length),
      );
      // 天気の出典は、いちばん下にまとめてある
      await t.scrollUntilVisible(
        find.byKey(const Key('weekend.weatherSource')),
        200,
      );
      expect(find.text('天気: 気象庁'), findsOneWidget);
    });

    testWidgets('別の案を見る: 理由を選んで送る。作れなければ今の案を残して知らせる', (t) async {
      final service = await openScreen(t);
      service.skipOutcome = SkipOutcome.noCandidates;
      await t.tap(find.byKey(const Key('weekend.skip')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('skip.reason.far')));
      await t.pump();
      await t.tap(find.byKey(const Key('skip.confirm')));
      await t.pumpAndSettle();
      expect(service.skipped.single.reason, SkipReason.far);
      expect(find.text('ほかに出せる案がありませんでした'), findsOneWidget);
      expect(find.byType(WeekendScreen), findsOneWidget);
    });

    testWidgets('1 週に 5 回を超えたら、別の案を押せない', (t) async {
      await openScreen(t, skipCount: maxSkipsPerWeek);
      await t.tap(find.byKey(const Key('weekend.skip')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('skip.limit')), findsOneWidget);
      expect(
        t.widget<FilledButton>(find.byKey(const Key('skip.confirm'))).onPressed,
        isNull,
      );
    });

    testWidgets('この案で行くが通信できずに失敗したら、案の画面のまま知らせる', (t) async {
      final service = await openScreen(t);
      service.failNext = WeekendError.unavailable;
      await t.tap(find.byKey(const Key('weekend.accept')));
      await t.pumpAndSettle();
      expect(find.text('予定に入れられませんでした。通信できる場所で、もう一度試してください。'), findsOneWidget);
      expect(find.byType(WeekendScreen), findsOneWidget);
    });

    testWidgets('読み込めなかったら「もう一度読み込む」を出す', (t) async {
      final service = FakeWeekendService()..watchError = Exception('offline');
      await t.pumpWidget(
        testApp([
          ...testOverrides(
            repo: MemoryAppRepository(seededData(withPartner: true)),
            weekend: service,
          ),
        ]),
      );
      await t.pumpAndSettle();
      final nav = t.state<NavigatorState>(find.byType(Navigator).first);
      nav.push(MaterialPageRoute<void>(builder: (_) => const WeekendScreen()));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('weekend.loadFailed')), findsOneWidget);

      service.watchError = null;
      await t.tap(find.text('もう一度読み込む'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('weekend.none')), findsOneWidget);
    });
  });

  testWidgets('設定の「週末の案を止める」は、確かめてからふたりの分を止める', (t) async {
    final service = await open(t, state: WeekendState(settings: settings));
    await openTab(t, '設定');
    await t.pumpAndSettle();
    expect(find.text('清澄白河'), findsOneWidget, reason: '設定の行に駅を出す');
    await t.tap(find.byKey(const Key('settings.weekend')));
    await t.pumpAndSettle();
    final stop = find.byKey(const Key('weekendSettings.stop'));
    await t.ensureVisible(stop);
    await t.tap(stop);
    await t.pumpAndSettle();
    expect(find.text('ふたりとも案が届かなくなります。設定からまた始められます。'), findsOneWidget);
    await t.tap(find.byKey(const Key('weekendSettings.stopConfirm')));
    await t.pumpAndSettle();
    expect(service.stops, 1);
    expect(find.text('週末の案を止めました'), findsOneWidget);
  });

  testWidgets('案から作った予定は、カレンダーから 3 か所のタイムラインを開ける', (t) async {
    final plan = Plan.fromJson({
      'id': 'plan1',
      'title': '清澄白河でアートとコーヒーの午後',
      'date': '2024-05-01',
      'createdBy': 'you',
      'createdAt': '2024-04-30T10:00:00.000',
      'updatedAt': '2024-04-30T10:00:00.000',
      'stops': suggestionJson()['stops'],
      'lat': 35.68,
      'lng': 139.8,
      'suggestionId': '2024-05-04',
    });
    await open(t, data: seededData(withPartner: true).copyWith(plans: [plan]));
    await openTab(t, 'カレンダー');
    // 日の予定は月の表の下にある
    await t.dragUntilVisible(
      find.byKey(const Key('calendar.plan.plan1')),
      find.byType(Scrollable).hitTestable().first,
      const Offset(0, -200),
    );
    // 一覧には時刻を出さず、回る場所だけ
    expect(
      find.descendant(
        of: find.byKey(const Key('calendar.plan.plan1')),
        matching: find.text('珈琲 汐見ほか1か所'),
      ),
      findsOneWidget,
    );
    await t.ensureVisible(find.byKey(const Key('calendar.plan.plan1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('calendar.plan.plan1')));
    await t.pumpAndSettle();
    expect(find.byType(PlanDetailScreen), findsOneWidget);
    expect(find.text('紙と光'), findsOneWidget);
    expect(find.byKey(const Key('weekend.accept')), findsNothing);

    // 削除は、この画面のごみ箱から (カレンダーの行に「…」は置かない)
    await t.tap(find.byKey(const Key('planDetail.delete')));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(OutlinedButton, '削除'));
    await t.pumpAndSettle();
    expect(find.byType(PlanDetailScreen), findsNothing);
    expect(find.byKey(const Key('calendar.plan.plan1')), findsNothing);
  });
}
