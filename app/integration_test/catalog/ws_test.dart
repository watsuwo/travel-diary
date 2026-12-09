// 画面カタログ: W (週末の案) と S (設定)。
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:odekake_techo/data/authenticator.dart';
import 'package:odekake_techo/data/notification_service.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/weekend.dart';

import '../../test/support/fakes.dart';
import 'support.dart';

/// 今週末 (11/28 土) の案。
WeekendSuggestion catalogSuggestion() =>
    WeekendSuggestion.tryParse('2026-11-28', {
      'date': '2026-11-28',
      'title': '清澄白河でアートとコーヒーの午後',
      'reasons': ['企画展が今週末で終わる', '土曜の午後は晴れる予報'],
      'budgetText': '入場料 1人1,200円',
      'weatherSummary': '晴れ',
      'status': 'proposed',
      'skipCount': 0,
      'stops': [
        {
          'startsAt': '13:00',
          'name': '珈琲 汐見',
          'note': null,
          'walkMinutes': null,
          'isMain': false,
          'lat': 35.683,
          'lng': 139.8,
        },
        {
          'startsAt': '14:30',
          'name': '紙と光の企画展',
          'note': '今週末まで',
          'walkMinutes': 8,
          'isMain': true,
          'lat': 35.68,
          'lng': 139.8,
        },
        {
          'startsAt': '17:00',
          'name': '深川の居酒屋 つくし',
          'note': null,
          'walkMinutes': 12,
          'isMain': false,
          'lat': 35.679,
          'lng': 139.797,
        },
      ],
    })!;

WeekendState catalogWeekendState({bool active = true}) => WeekendState(
  settings: WeekendSettings(
    active: active,
    stationId: 'kiyosumi',
    stationName: '清澄白河',
    genres: {
      'me': [Genre.art, Genre.cafe],
      'you': [Genre.nature],
    },
  ),
  suggestion: catalogSuggestion(),
);

const catalogStations = [
  Station(id: 'kiyosumi', name: '清澄白河', kana: 'きよすみしらかわ', regionId: 'tokyo'),
  Station(id: 'kiyose', name: '清瀬', kana: 'きよせ', regionId: 'tokyo'),
  Station(id: 'kiyota', name: '清田', kana: 'きよた', regionId: 'tokyo'),
];

void registerW(IntegrationTestWidgetsFlutterBinding b) {
  Future<void> weekend(Cat c, {WeekendState? state}) async {
    final service = FakeWeekendService(
      state: state ?? catalogWeekendState(),
      stations: catalogStations,
    );
    await c.start(data: catalogData(), weekend: service);
    await c.tapKey('home.weekend.open');
  }

  catalogTest(b, 'W01', (c) async {
    await weekend(c);
    await c.shot('W01');
  });
  catalogTest(b, 'W09', (c) async {
    await weekend(c);
    await c.shot('W09');
  }, dark: true);
  catalogTest(b, 'W02', (c) async {
    await weekend(c);
    await c.tapKey('timeline.stop.0');
    await c.shot('W02');
  });
  catalogTest(b, 'W03', (c) async {
    await weekend(c);
    await c.tapKey('weekend.skip');
    await c.shot('W03');
  });
  catalogTest(b, 'W04', (c) async {
    await weekend(c);
    await c.tapKey('weekend.skip');
    await c.tapKey('skip.reason.far');
    await c.shot('W04');
  });
  catalogTest(b, 'W05', (c) async {
    // 「この案で行く」で入った予定 (案の 3 か所を持つ)
    final s = catalogSuggestion();
    final data = catalogData();
    await c.start(
      data: data.copyWith(
        plans: [
          ...data.plans,
          catalogPlan(
            'pw',
            s.title,
            s.date,
            by: 'you',
            stops: s.stops,
            suggestionId: s.weekId,
          ),
        ],
      ),
    );
    await c.tapTab('カレンダー');
    await c.tapKey('calendar.plan.pw');
    await c.shot('W05');
  });

  Future<void> settings(Cat c) async {
    final service = FakeWeekendService(
      state: catalogWeekendState(),
      stations: catalogStations,
    );
    await c.start(data: catalogData(), weekend: service);
    await c.tapTab('設定');
    await c.tapKey('settings.weekend');
  }

  catalogTest(b, 'W06', (c) async {
    await settings(c);
    await c.shot('W06');
  });
  catalogTest(b, 'W07', (c) async {
    await settings(c);
    // 駅は文字を変えると選び直しになる
    await c.enter('weekendSettings.station', '清');
    await c.t.pump(const Duration(milliseconds: 400));
    await c.settle();
    await c.shot('W07');
  });
  catalogTest(b, 'W08', (c) async {
    await settings(c);
    await c.tapKey('weekendSettings.stop');
    await c.shot('W08');
  });
}

void registerS(IntegrationTestWidgetsFlutterBinding b) {
  Future<void> settings(
    Cat c, {
    AppData? data,
    bool account = false,
    bool weekend = false,
    FakeNotificationService? notifications,
    FakeCalendarSource? calendar,
  }) async {
    await c.start(
      data: data ?? catalogData(),
      account: account ? CatalogAccount() : null,
      weekend: weekend
          ? FakeWeekendService(
              state: catalogWeekendState(),
              stations: catalogStations,
            )
          : null,
      notifications: notifications,
      calendar: calendar,
    );
    await c.tapTab('設定');
  }

  catalogTest(b, 'S01', (c) async {
    await settings(c);
    await c.shot('S01');
  });
  catalogTest(b, 'S22', (c) async {
    await settings(c);
    await c.shot('S22');
  }, dark: true);
  catalogTest(b, 'S02', (c) async {
    await settings(c);
    await c.tapText('あなたの呼び名');
    await c.shot('S02');
  });
  catalogTest(b, 'S03', (c) async {
    await settings(c);
    await c.tapText('付き合った日');
    await c.shot('S03');
  });
  catalogTest(b, 'S04', (c) async {
    await settings(c);
    await c.tapKey('settings.birthday.me');
    await c.shot('S04');
  });
  catalogTest(b, 'S05', (c) async {
    await settings(c);
    await c.tapKey('settings.addAnniversary');
    await c.shot('S05');
  });
  catalogTest(b, 'S06', (c) async {
    await settings(c);
    await c.tapKey('settings.addAnniversary');
    await c.tapKey('anniversary.date');
    await c.shot('S06');
  });
  catalogTest(b, 'S07', (c) async {
    await settings(c);
    await c.tapKey('settings.anniversary.a1');
    await c.shot('S07');
  });
  catalogTest(b, 'S08', (c) async {
    await settings(c, calendar: FakeCalendarSource(access: true));
    await c.tapKey('settings.calendarSync');
    await c.tapKey('settings.calendarPick');
    await c.shot('S08');
  });
  catalogTest(b, 'S09', (c) async {
    await settings(
      c,
      notifications: FakeNotificationService(
        current: NotificationPermission.granted,
      ),
    );
    await c.tapKey('settings.notifications');
    await c.shot('S09');
  });
  catalogTest(b, 'S10', (c) async {
    await settings(
      c,
      notifications: FakeNotificationService(
        current: NotificationPermission.granted,
      ),
    );
    await c.scrollToEnd();
    await c.shot('S10');
  });
  catalogTest(b, 'S11', (c) async {
    await settings(c);
    await c.tapKey('settings.howTo');
    await c.shot('S11');
  });
  catalogTest(b, 'S12', (c) async {
    await settings(c);
    await c.tapKey('settings.unpair');
    await c.shot('S12');
  });
  catalogTest(b, 'S13', (c) async {
    await settings(c);
    await c.tapKey('settings.unpair');
    await c.tapKey('unpair.submit');
    await c.shot('S13');
  });
  catalogTest(b, 'S14', (c) async {
    await c.start(
      data: catalogData(),
      lockStore: MemoryAppLockStore(true),
      authenticator: FakeAuthenticator(result: AuthResult.failed),
    );
    await c.shot('S14');
  });
  catalogTest(b, 'S15', (c) async {
    await settings(c, account: true);
    await c.tapKey('settings.account');
    await c.shot('S15');
  });
  catalogTest(b, 'S16', (c) async {
    await settings(c, account: true);
    await c.tapKey('settings.account');
    await c.tapKey('account.signOut');
    await c.shot('S16');
  });
  catalogTest(b, 'S17', (c) async {
    await settings(c, account: true);
    await c.tapKey('settings.account');
    await c.tapKey('account.delete');
    await c.shot('S17');
  });
  catalogTest(b, 'S18', (c) async {
    await settings(c, account: true);
    await c.tapKey('settings.account');
    await c.tapKey('account.delete');
    await c.tapKey('deleteAccount.submit');
    await c.shot('S18');
  });
  catalogTest(b, 'S19', (c) async {
    final data = catalogData();
    await c.start(
      data: data.copyWith(
        pair: data.pair!.unpair(by: 'you', at: DateTime(2026, 11, 20)),
      ),
    );
    await c.shot('S19');
  });
  catalogTest(b, 'S20', (c) async {
    await settings(c, account: true, weekend: true);
    await c.shot('S20');
  });
  catalogTest(b, 'S21', (c) async {
    await settings(c, account: true, weekend: true);
    await c.scrollToEnd();
    await c.shot('S21');
  });
}

void main() {
  final b = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  registerW(b);
  registerS(b);
}
