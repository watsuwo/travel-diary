// イベントの画面 (docs/DESIGN.md の「イベント」): ホームの節・12 イベントの一覧・13 イベントの設定・
// 行きたい場所に入れたあとの会期の表示。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/hint_store.dart';
import 'package:odekake_techo/domain/events.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/event_settings_screen.dart';
import 'package:odekake_techo/ui/events_screen.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

/// 東京都の一覧があるアプリを開く。[region] を渡すと、その都道府県を選んだペアにする。
Future<(FakeEventService, MemoryAppRepository)> open(
  WidgetTester t, {
  String? region,
  AppData? data,
  EventFeed? feed,
  MemoryHintStore? hints,
  FakeNotificationService? notifications,
}) async {
  final repo = MemoryAppRepository(
    withEventRegion(data ?? seededData(withPartner: true), region),
  );
  final service = FakeEventService(
    repo: repo,
    feeds: {'tokyo': feed ?? tokyoFeed()},
  );
  await t.pumpWidget(
    testApp(
      testOverrides(
        repo: repo,
        events: service,
        hints: hints,
        notifications: notifications,
      ),
    ),
  );
  await t.pumpAndSettle();
  return (service, repo);
}

void main() {
  group('ホームの節', () {
    testWidgets('都道府県を選んでいなければ「近くのイベントを受け取る」。「あとで」で閉じたら 7 日は出さない', (t) async {
      final hints = MemoryHintStore();
      await open(t, hints: hints);
      expect(find.text('近くのイベントを受け取る'), findsOneWidget);
      await t.tap(find.byKey(const Key('home.eventsIntro.later')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('home.eventsIntro')), findsNothing);
      expect(hints.snoozes('eventsIntro').count, 1);
    });

    testWidgets('相手が加わる前から出す。イベントを使えない版 (Firebase につないでいない) では出さない', (t) async {
      await open(t, data: seededData());
      expect(find.byKey(const Key('home.eventsIntro')), findsOneWidget);

      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        testApp(
          testOverrides(
            repo: MemoryAppRepository(seededData(withPartner: true)),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const Key('home.eventsIntro')), findsNothing);
      await openTab(t, '設定');
      expect(find.byKey(const Key('settings.events')), findsNothing);
    });

    testWidgets('「はじめる」で都道府県を選ぶと、ペアに書き、ホームにその都道府県のイベントが出る', (t) async {
      final (service, repo) = await open(t);
      await t.tap(find.byKey(const Key('home.eventsIntro.start')));
      await t.pumpAndSettle();
      expect(find.byType(EventSettingsScreen), findsOneWidget);
      await t.tap(find.byKey(const Key('eventSettings.region.tokyo')));
      await t.pumpAndSettle();
      expect(find.text('設定を保存しました'), findsOneWidget);
      expect(service.regionsSet, ['tokyo']);
      expect((await repo.load())!.pair!.eventRegion, 'tokyo');

      Navigator.of(t.element(find.byType(EventSettingsScreen))).pop();
      await t.pumpAndSettle();
      expect(find.text('東京都のイベント'), findsOneWidget);
      // 今週末に開いているもの (e1) が先
      expect(find.textContaining('企画展 e1'), findsOneWidget);
    });

    testWidgets('「行きたい」で行きたい場所になり、行には「入れました」。行きたいの一覧に会期が出る', (t) async {
      final (_, repo) = await open(t, region: 'tokyo');
      await t.tap(find.byKey(const Key('event.e1.save')));
      await t.pumpAndSettle();
      expect(find.text('行きたいに入れました'), findsOneWidget);
      final place = (await repo.load())!.places.single;
      expect(place.eventId, 'e1');
      expect(place.endsOn, DateTime(2024, 5, 26));
      expect(place.area, const PlaceArea(prefecture: '東京都', city: '江東区'));
      expect(
        find.descendant(
          of: find.byKey(const Key('event.e1')),
          matching: find.text('入れました'),
        ),
        findsOneWidget,
      );

      await openTab(t, '行きたい');
      expect(find.textContaining('企画展 e1'), findsOneWidget);
      expect(find.byKey(Key('place.${place.id}.period')), findsOneWidget);
      expect(find.textContaining('5月26日'), findsOneWidget);
    });

    testWidgets('書けなかったら「入れられませんでした」と出し、行きたい場所は増えない', (t) async {
      final repo = MemoryAppRepository(
        withEventRegion(seededData(withPartner: true), 'tokyo'),
      );
      await t.pumpWidget(
        testApp(
          testOverrides(
            repo: _FailingPlaces(repo),
            events: FakeEventService(repo: repo, feeds: {'tokyo': tokyoFeed()}),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('event.e1.save')));
      await t.pumpAndSettle();
      expect(find.text('入れられませんでした。通信できる場所で、もう一度試してください。'), findsOneWidget);
      expect((await repo.load())!.places, isEmpty);
    });

    testWidgets('出せるイベントがなければ、節ごと出さない', (t) async {
      await open(t, region: 'tokyo', feed: tokyoFeed(const []));
      expect(find.byKey(const Key('home.events')), findsNothing);
      expect(find.byKey(const Key('home.eventsIntro')), findsNothing);
    });
  });

  group('12 イベントの一覧', () {
    testWidgets('はじめは今月。今週末に開いているものは先頭に「今週末」の札。月を切り替えるとその月のもの。ジャンルの札で絞れる', (
      t,
    ) async {
      await open(
        t,
        region: 'tokyo',
        feed: tokyoFeed([
          testEvent(
            'e2',
            startsOn: DateTime(2024, 5, 18),
            endsOn: DateTime(2024, 5, 19),
            genre: EventGenre.music,
          ),
          testEvent('e1'),
          testEvent(
            'e3',
            startsOn: DateTime(2024, 6, 8),
            endsOn: DateTime(2024, 6, 9),
            genre: EventGenre.stage,
          ),
        ]),
      );
      await t.tap(find.byKey(const Key('home.events.all')));
      await t.pumpAndSettle();
      expect(find.byType(EventsScreen), findsOneWidget);
      // 今月 (5月)・6月・7月
      expect(find.text('5月'), findsOneWidget);
      expect(find.text('7月'), findsOneWidget);
      expect(find.textContaining('企画展 e1'), findsOneWidget);
      expect(find.textContaining('企画展 e2'), findsOneWidget);
      expect(find.textContaining('企画展 e3'), findsNothing);
      // 今週末に開いている e1 が先で、「今週末」の札。まだ始まっていない e2 は会期の範囲
      expect(
        t.getTopLeft(find.textContaining('企画展 e1')).dy,
        lessThan(t.getTopLeft(find.textContaining('企画展 e2')).dy),
      );
      expect(find.textContaining('今\u2060週\u2060末'), findsOneWidget);
      expect(find.textContaining('5月18日(土)〜5月19日(日)'), findsOneWidget);

      await t.tap(find.byKey(const Key('events.genre.music')));
      await t.pumpAndSettle();
      expect(find.textContaining('企画展 e1'), findsNothing);
      expect(find.textContaining('企画展 e2'), findsOneWidget);

      await t.tap(find.text('6月'));
      await t.pumpAndSettle();
      expect(find.textContaining('企画展 e3'), findsOneWidget);
      expect(find.textContaining('企画展 e2'), findsNothing);
    });

    testWidgets('行を押すと、会期・料金・会場と「公式ページを開く」「行きたい」のシート', (t) async {
      await open(t, region: 'tokyo');
      await t.tap(find.byKey(const Key('home.events.all')));
      await t.pumpAndSettle();
      await t.tap(find.textContaining('企画展 e1'));
      await t.pumpAndSettle();
      expect(find.text('会期'), findsOneWidget);
      expect(find.text('一般 1,200円'), findsOneWidget);
      expect(find.text('汐見区立美術館・江東区'), findsOneWidget);
      expect(find.byKey(const Key('eventSheet.official')), findsOneWidget);
      expect(find.widgetWithText(FilledButton, '行きたい'), findsOneWidget);
    });

    testWidgets('選んだ月に 1 件もなければ、そう書く', (t) async {
      await open(
        t,
        region: 'tokyo',
        feed: tokyoFeed([testEvent('later', startsOn: DateTime(2024, 5, 11))]),
      );
      // ホームは今週末のものがなくても、始まりが近いもので埋める
      expect(find.textContaining('企画展 later'), findsOneWidget);
      await t.tap(find.byKey(const Key('home.events.all')));
      await t.pumpAndSettle();
      expect(find.textContaining('企画展 later'), findsOneWidget);
      await t.tap(find.text('6月'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('events.none')), findsOneWidget);
      expect(find.text('この月のイベントは、まだ見つかっていません。一覧は毎週入れ替わります。'), findsOneWidget);
    });

    testWidgets('木曜の夜の通知 (events) から開ける', (t) async {
      final notifications = FakeNotificationService();
      await open(t, region: 'tokyo', notifications: notifications);
      notifications.open('events');
      await t.pumpAndSettle();
      expect(find.byType(EventsScreen), findsOneWidget);
    });

    testWidgets('読めなかったら、ホームには出さず、一覧は「読み込めませんでした」', (t) async {
      final repo = MemoryAppRepository(
        withEventRegion(seededData(withPartner: true), 'tokyo'),
      );
      final service = FakeEventService(
        repo: repo,
        feeds: {'tokyo': tokyoFeed()},
      )..watchError = Exception('offline');
      final notifications = FakeNotificationService();
      await t.pumpWidget(
        testApp(
          testOverrides(
            repo: repo,
            events: service,
            notifications: notifications,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const Key('home.events')), findsNothing);
      notifications.open('events');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('events.loadFailed')), findsOneWidget);
    });
  });

  group('13 イベントの設定', () {
    testWidgets('設定の行に都道府県を出し、「受け取らない」にすると消す', (t) async {
      final (service, repo) = await open(t, region: 'tokyo');
      await openTab(t, '設定');
      expect(
        find.descendant(
          of: find.byKey(const Key('settings.events')),
          matching: find.text('東京都'),
        ),
        findsOneWidget,
      );
      await t.tap(find.byKey(const Key('settings.events')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('eventSettings.off')));
      await t.pumpAndSettle();
      expect(service.regionsSet, [null]);
      expect((await repo.load())!.pair!.eventRegion, isNull);
      Navigator.of(t.element(find.byType(EventSettingsScreen))).pop();
      await t.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('settings.events')),
          matching: find.text('オフ'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('書けなかったら「保存できませんでした」と出し、そのまま', (t) async {
      final (service, repo) = await open(t);
      service.failNext = true;
      await openTab(t, '設定');
      await t.tap(find.byKey(const Key('settings.events')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('eventSettings.region.tokyo')));
      await t.pumpAndSettle();
      expect(find.text('保存できませんでした。通信できる場所で、もう一度試してください。'), findsOneWidget);
      expect((await repo.load())!.pair!.eventRegion, isNull);
    });
  });

  group('行きたいに入れたイベント', () {
    Place fromEvent(String id, DateTime endsOn, {DateTime? startsOn}) => Place(
      id: id,
      name: 'イベント $id',
      addedBy: 'me',
      createdAt: DateTime(2024, 4, 1),
      updatedAt: DateTime(2024, 4, 1),
      eventId: id,
      startsOn: startsOn,
      endsOn: endsOn,
    );

    testWidgets('会期が過ぎたものは「行きたい」から外し、「すべて」に「会期終了」で出す。詳しい画面に「この日行く」は出さない', (
      t,
    ) async {
      await open(
        t,
        data: seededData(withPartner: true).copyWith(
          places: [
            fromEvent('ended', DateTime(2024, 4, 30)),
            fromEvent('open', DateTime(2024, 5, 26)),
          ],
        ),
      );
      await openTab(t, '行きたい');
      expect(find.text('イベント open'), findsOneWidget);
      expect(find.text('イベント ended'), findsNothing);

      await t.tap(find.byKey(const Key('places.filter.all')));
      await t.pumpAndSettle();
      expect(find.text('イベント ended'), findsOneWidget);
      expect(find.text('会期終了'), findsOneWidget);

      await t.tap(find.text('イベント ended'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('place.period')), findsOneWidget);
      expect(find.byKey(const Key('place.schedule')), findsNothing);
    });

    testWidgets('「この日行く」の候補は、会期の終わりまでの日だけ', (t) async {
      await open(
        t,
        data: seededData(withPartner: true).copyWith(
          // 5月1日(水) に見て、会期は 5月4日(土) まで
          places: [fromEvent('soon', DateTime(2024, 5, 4))],
        ),
      );
      await openTab(t, '行きたい');
      await t.tap(find.text('イベント soon'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('place.schedule')));
      await t.pumpAndSettle();
      // 週末は 5月4日(土) だけで、足りない分は平日 (2日・3日) で埋める
      expect(find.byKey(const Key('datePick.suggestion0')), findsOneWidget);
      expect(find.byKey(const Key('datePick.suggestion2')), findsOneWidget);
      expect(find.byKey(const Key('datePick.suggestion3')), findsNothing);
    });

    testWidgets('まだ始まっていないものは会期の範囲を出し、「この日行く」の候補は会期の始まりからの日だけ', (t) async {
      await open(
        t,
        data: seededData(withPartner: true).copyWith(
          // 5月1日(水) に見て、会期は 6月8日(土)〜6月30日(日)
          places: [
            fromEvent(
              'june',
              DateTime(2024, 6, 30),
              startsOn: DateTime(2024, 6, 8),
            ),
          ],
        ),
      );
      await openTab(t, '行きたい');
      expect(find.textContaining('6月8日(土)〜6月30日(日)'), findsWidgets);
      await t.tap(find.text('イベント june'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('place.schedule')));
      await t.pumpAndSettle();
      // 候補の 1 つ目は会期の始まりの 6月8日(土)
      expect(
        find.descendant(
          of: find.byKey(const Key('datePick.suggestion0')),
          matching: find.textContaining('6.8'),
        ),
        findsWidgets,
      );
    });
  });
}

/// 行きたい場所を書けない置き場所 (圏外で書けなかったのと同じ)。
class _FailingPlaces extends MemoryAppRepository {
  _FailingPlaces(MemoryAppRepository inner) : super(inner.data);

  @override
  Future<void> addPlace(Place place) => Future.error(Exception('offline'));
}
