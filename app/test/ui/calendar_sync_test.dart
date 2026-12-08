// 端末カレンダーの予定のある日を、空き日の提案から除く (設定でオンにしたときだけ)。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/calendar_sync_store.dart';
import 'package:odekake_techo/domain/busy_days.dart';
import 'package:odekake_techo/domain/models.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show findTicketDate, openTab;

Future<void> openSettings(WidgetTester t) async {
  await openTab(t, '設定');
  await t.pumpAndSettle();
}

Future<void> tapTile(WidgetTester t, String key) async {
  final tile = find.byKey(Key(key));
  await t.ensureVisible(tile);
  await t.pumpAndSettle();
  await t.tap(tile);
  await t.pumpAndSettle();
}

/// 土曜 5/4 の昼の予定 (ホームのカレンダー) と、日曜 5/5 の祝日 (祝日のカレンダー)。
FakeCalendarSource calendarWithEvents({bool access = false}) =>
    FakeCalendarSource(
      access: access,
      events: {
        'home': [
          CalendarSpan(
            start: DateTime(2024, 5, 4, 12),
            end: DateTime(2024, 5, 4, 13),
          ),
        ],
        'holidays': [
          CalendarSpan(
            start: DateTime(2024, 5, 5),
            end: DateTime(2024, 5, 6),
            allDay: true,
          ),
        ],
      },
    );

void main() {
  testWidgets('オンにすると許可を求め、予定のある日 (日付だけ) を保存する。祝日のカレンダーははじめは読まない', (t) async {
    final repo = MemoryAppRepository(seededData());
    final calendar = calendarWithEvents();
    final store = MemoryCalendarSyncStore();
    await t.pumpWidget(
      testApp(
        testOverrides(repo: repo, calendar: calendar, calendarSync: store),
      ),
    );
    await t.pumpAndSettle();
    await openSettings(t);
    await tapTile(t, 'settings.calendarSync');

    expect(calendar.requests, 1);
    expect(store.settings.enabled, isTrue);
    expect(calendar.read.last, ['home']);
    expect(repo.data!.busy, {
      'me': {DateTime(2024, 5, 4)},
    });

    // カレンダーに灰色の点が出る
    await openTab(t, 'カレンダー');
    expect(find.byKey(const Key('calendar.busy.2024-05-04')), findsOneWidget);
  });

  testWidgets('許可を断られたらオンにせず、端末の設定を開けるようにする', (t) async {
    final calendar = FakeCalendarSource(grant: false);
    final store = MemoryCalendarSyncStore();
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: MemoryAppRepository(seededData()),
          calendar: calendar,
          calendarSync: store,
        ),
      ),
    );
    await t.pumpAndSettle();
    await openSettings(t);
    await tapTile(t, 'settings.calendarSync');

    expect(store.settings.enabled, isFalse);
    expect(find.text('カレンダーへのアクセスが許可されていません'), findsOneWidget);
    await t.tap(find.text('設定を開く'));
    await t.pumpAndSettle();
    expect(calendar.settingsOpened, 1);
  });

  testWidgets('オフにすると、保存した自分の「予定あり」を消す (相手の分は残す)', (t) async {
    final data = seededData(withPartner: true);
    final repo = MemoryAppRepository(
      data.copyWith(
        busy: {
          'me': {DateTime(2024, 5, 4)},
          'you': {DateTime(2024, 5, 11)},
        },
      ),
    );
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: repo,
          calendar: calendarWithEvents(access: true),
          calendarSync: MemoryCalendarSyncStore(
            const CalendarSyncSettings(enabled: true),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await openSettings(t);
    await tapTile(t, 'settings.calendarSync');

    expect(repo.data!.busy, {
      'you': {DateTime(2024, 5, 11)},
    });
  });

  testWidgets('読むカレンダーを選び直すと、読み直して保存する', (t) async {
    final repo = MemoryAppRepository(seededData());
    final calendar = calendarWithEvents(access: true);
    final store = MemoryCalendarSyncStore(
      const CalendarSyncSettings(enabled: true),
    );
    await t.pumpWidget(
      testApp(
        testOverrides(repo: repo, calendar: calendar, calendarSync: store),
      ),
    );
    await t.pumpAndSettle();
    // 開いたときに読む
    expect(repo.data!.busy['me'], {DateTime(2024, 5, 4)});

    await openSettings(t);
    await tapTile(t, 'settings.calendarPick');
    // はじめは書き込めるカレンダーだけ選んである
    expect(
      t
          .widget<CheckboxListTile>(find.byKey(const Key('calendarPick.home')))
          .value,
      isTrue,
    );
    expect(
      t
          .widget<CheckboxListTile>(
            find.byKey(const Key('calendarPick.holidays')),
          )
          .value,
      isFalse,
    );
    await t.tap(find.byKey(const Key('calendarPick.holidays')));
    await t.pumpAndSettle();

    expect(store.settings.calendarIds, {'home', 'holidays'});
    expect(repo.data!.busy['me'], {DateTime(2024, 5, 4), DateTime(2024, 5, 5)});
  });

  testWidgets('日付を選ぶ画面は、ふたりの「予定あり」の日を候補から除く', (t) async {
    final data = seededData(withPartner: true);
    final repo = MemoryAppRepository(
      data.copyWith(
        places: [
          Place(
            updatedAt: DateTime(2024, 4, 1),
            id: 'p',
            name: '海辺のカフェ',
            tag: PlaceTag.food,
            addedBy: 'me',
            createdAt: DateTime(2024, 4, 1),
          ),
        ],
        // 相手が土曜、自分が日曜に予定あり
        busy: {
          'you': {DateTime(2024, 5, 4)},
          'me': {DateTime(2024, 5, 5)},
        },
      ),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    await t.tap(find.text('海辺のカフェ'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('place.schedule')));
    await t.pumpAndSettle();

    // 5/4・5/5 を飛ばして、次の週末の 5/11 (土) から
    expect(findTicketDate(DateTime(2024, 5, 4)), findsNothing);
    expect(findTicketDate(DateTime(2024, 5, 5)), findsNothing);
    expect(findTicketDate(DateTime(2024, 5, 11)), findsOneWidget);
    expect(find.byKey(const Key('datePick.usesCalendars')), findsOneWidget);
  });

  testWidgets('オフのままなら読まない・許可も求めない', (t) async {
    final calendar = calendarWithEvents(access: true);
    final repo = MemoryAppRepository(seededData());
    await t.pumpWidget(testApp(testOverrides(repo: repo, calendar: calendar)));
    await t.pumpAndSettle();
    expect(calendar.read, isEmpty);
    expect(calendar.requests, 0);
    expect(repo.data!.busy, isEmpty);
  });
}
