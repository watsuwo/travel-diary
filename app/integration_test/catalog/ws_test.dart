// 画面カタログ: W (イベント) と S (設定)。
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:odekake_techo/data/authenticator.dart';
import 'package:odekake_techo/data/notification_service.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/app_mark.dart';
import 'package:odekake_techo/domain/events.dart';

import '../../test/support/fakes.dart';
import 'support.dart';

/// 東京都の一覧。「いま」は 2026-11-26 (木)、今週末は 11/28 (土)・29 (日)。
EventFeed catalogFeed() {
  EventItem e(
    String id,
    String title,
    EventGenre genre,
    String venue,
    String area,
    DateTime startsOn,
    DateTime endsOn, {
    String? price,
    bool? reservation,
    DateTime? addedOn,
  }) => EventItem(
    id: id,
    title: title,
    genre: genre,
    venueName: venue,
    area: area,
    startsOn: startsOn,
    endsOn: endsOn,
    hoursText: '10:00〜18:00',
    priceText: price,
    requiresReservation: reservation,
    url: 'https://example.com/events/$id',
    location: const PlaceLocation(35.68, 139.8),
    addedOn: addedOn,
  );
  return EventFeed(
    regionId: 'tokyo',
    name: '東京都',
    nameEn: 'Tokyo',
    events: [
      e(
        'paper',
        '紙と光 — 和紙と照明の企画展',
        EventGenre.art,
        '汐見区立美術館',
        '江東区',
        DateTime(2026, 10, 3),
        DateTime(2026, 11, 29),
        price: '一般 1,200円',
        reservation: false,
      ),
      e(
        'market',
        '冬のクラフトマーケット',
        EventGenre.shopping,
        '木場の森公園',
        '江東区',
        DateTime(2026, 11, 28),
        DateTime(2026, 11, 29),
        price: '入場無料',
        addedOn: DateTime(2026, 11, 25),
      ),
      e(
        'ginkgo',
        '神宮外苑いちょう祭り',
        EventGenre.nature,
        '明治神宮外苑',
        '港区',
        DateTime(2026, 11, 14),
        DateTime(2026, 12, 6),
        price: '入場無料',
      ),
      e(
        'candle',
        'キャンドルづくり体験',
        EventGenre.workshop,
        'アトリエ 灯',
        '台東区',
        DateTime(2026, 11, 1),
        DateTime(2026, 12, 20),
        price: '1人 3,500円',
        reservation: true,
      ),
      e(
        'jazz',
        '冬の夜のジャズライブ',
        EventGenre.music,
        '深川ホール',
        '江東区',
        DateTime(2026, 12, 5),
        DateTime(2026, 12, 5),
        price: '前売 4,000円',
        reservation: true,
        addedOn: DateTime(2026, 11, 26),
      ),
      e(
        'stollen',
        'シュトーレン祭り',
        EventGenre.food,
        '日比谷の広場',
        '千代田区',
        DateTime(2026, 12, 3),
        DateTime(2026, 12, 8),
        price: '入場無料',
      ),
    ],
  );
}

/// 受け取る都道府県を東京都にしたペアと、その一覧。
(MemoryAppRepository, FakeEventService) catalogEvents({
  String? region = 'tokyo',
  AppData? data,
}) {
  final d = data ?? catalogData();
  final repo = MemoryAppRepository(
    d.copyWith(
      pair: Pair.fromJson({...d.pair!.toJson(), 'eventRegion': region}),
    ),
  );
  return (repo, FakeEventService(repo: repo, feeds: {'tokyo': catalogFeed()}));
}

void registerW(IntegrationTestWidgetsFlutterBinding b) {
  Future<void> start(Cat c, {String? region = 'tokyo', AppData? data}) async {
    final (repo, service) = catalogEvents(region: region, data: data);
    await c.start(data: repo.data, repository: repo, events: service);
  }

  // 12 イベントの一覧 (今週末)
  catalogTest(b, 'W01', (c) async {
    await start(c);
    await c.tapKey('home.events.all');
    await c.shot('W01');
  });
  catalogTest(b, 'W09', (c) async {
    await start(c);
    await c.tapKey('home.events.all');
    await c.shot('W09');
  }, dark: true);
  // イベントの詳しいシート
  catalogTest(b, 'W02', (c) async {
    await start(c);
    await c.tapKey('home.events.all');
    await c.tapKey('event.paper');
    await c.shot('W02');
  });
  // 2週間
  catalogTest(b, 'W03', (c) async {
    await start(c);
    await c.tapKey('home.events.all');
    await c.tapText('2週間');
    await c.shot('W03');
  });
  // ホームのイベントの節
  catalogTest(b, 'W04', (c) async {
    await start(c);
    await c.scrollTo(c.key('home.events'), alignment: 0.1);
    await c.shot('W04');
  });
  // まだ選んでいないときのホームの案内
  catalogTest(b, 'W05', (c) async {
    await start(c, region: null);
    await c.scrollTo(c.key('home.eventsIntro'), alignment: 0.1);
    await c.shot('W05');
  });
  // 13 イベントの設定
  catalogTest(b, 'W06', (c) async {
    await start(c);
    await c.tapTab('設定');
    await c.tapKey('settings.events');
    await c.shot('W06');
  });
  // 行きたいに入れたイベント (会期が出る)
  catalogTest(b, 'W07', (c) async {
    await start(c);
    // ホームの節から入れる (一覧の画面には下のタブがない)
    await c.scrollTo(c.key('event.paper.save'), alignment: 0.5);
    await c.tapKey('event.paper.save');
    await c.tapTab('行きたい');
    await c.shot('W07');
  });
  // 会期が過ぎたイベント (「すべて」に「会期終了」で出る)
  catalogTest(b, 'W08', (c) async {
    final data = catalogData();
    await start(
      c,
      data: data.copyWith(
        places: [
          ...data.places,
          Place(
            id: 'ended',
            name: '秋のバラフェスタ',
            addedBy: 'you',
            createdAt: DateTime(2026, 10, 10),
            updatedAt: DateTime(2026, 10, 10),
            eventId: 'rose',
            endsOn: DateTime(2026, 11, 3),
            area: const PlaceArea(prefecture: '東京都', city: '北区'),
          ),
        ],
      ),
    );
    await c.tapTab('行きたい');
    await c.tapKey('places.filter.all');
    await c.shot('W08');
  });
}

void registerS(IntegrationTestWidgetsFlutterBinding b) {
  Future<void> settings(
    Cat c, {
    AppData? data,
    bool account = false,
    bool events = false,
    FakeNotificationService? notifications,
    FakeCalendarSource? calendar,
  }) async {
    final (repo, service) = catalogEvents(data: data);
    await c.start(
      data: repo.data,
      repository: repo,
      account: account ? CatalogAccount() : null,
      events: events ? service : null,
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
    // 2026-12-16 に「読むカレンダー」(予定あり) をやめたので、予定の同期のカレンダーを選ぶ画面
    await c.tapKey('settings.planSync');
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
    await settings(c, account: true, events: true);
    await c.shot('S20');
  });
  catalogTest(b, 'S21', (c) async {
    await settings(c, account: true, events: true);
    await c.scrollToEnd();
    await c.shot('S21');
  });
}

void main() {
  final b = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // ずっと続くキャラクターの動きは、止まるのを待つ操作 (pumpAndSettle) を終わらせないので止める
  WalkingPair.idle = false;
  registerW(b);
  registerS(b);
}
