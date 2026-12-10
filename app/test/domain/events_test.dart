// イベントの一覧の並び・範囲・行きたい場所への変換 (lib/domain/events.dart)。
import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/domain/events.dart';
import 'package:odekake_techo/domain/models.dart';

import '../support/fakes.dart';

void main() {
  // 2024-05-01 は水曜。今週末は 5月4日(土)・5日(日)
  final wed = DateTime(2024, 5, 1);

  test('サーバーの 1 件を読む。名前・会期が読めない、終わりが始まりより前、http・https 以外のページは読まない', () {
    final e = EventItem.tryParse({
      'id': 'e1',
      'title': '紙と光',
      'genre': 'art',
      'startsOn': '2024-04-01',
      'endsOn': '2024-05-26',
      'closedDates': ['2024-05-07', '5月8日'],
      'url': 'https://museum.example/a',
      'lat': 35.68,
      'lng': 139.8,
      'addedOn': '2024-04-30',
      'requiresReservation': false,
    })!;
    expect(e.genre, EventGenre.art);
    expect(e.closedDates, {DateTime(2024, 5, 7)});
    expect(e.location, const PlaceLocation(35.68, 139.8));
    expect(e.requiresReservation, isFalse);
    expect(
      EventItem.tryParse({
        'id': 'x',
        'title': '',
        'startsOn': '2024-04-01',
        'endsOn': '2024-04-02',
      }),
      isNull,
    );
    expect(
      EventItem.tryParse({
        'id': 'x',
        'title': 'x',
        'startsOn': '2024-04-02',
        'endsOn': '2024-04-01',
      }),
      isNull,
    );
    expect(
      EventItem.tryParse({
        'id': 'x',
        'title': 'x',
        'startsOn': '2024-04-01',
        'endsOn': '2024-04-02',
        'url': 'javascript:alert(1)',
      })!.url,
      isNull,
    );
  });

  test('今週末に開いているかは、残りの土日のどちらかが会期の中で休みの日でないこと', () {
    expect(remainingWeekend(wed), [DateTime(2024, 5, 4), DateTime(2024, 5, 5)]);
    expect(remainingWeekend(DateTime(2024, 5, 5)), [DateTime(2024, 5, 5)]);
    final events = [
      testEvent('open'),
      testEvent(
        'closed',
        closedDates: {DateTime(2024, 5, 4), DateTime(2024, 5, 5)},
      ),
      testEvent(
        'next',
        startsOn: DateTime(2024, 5, 11),
        endsOn: DateTime(2024, 5, 12),
      ),
    ];
    expect(eventsFor(events, wed, range: EventRange.weekend).map((e) => e.id), [
      'open',
    ]);
    // 2 週間では全部。終わりが近い順 (同じ日なら ID の順)
    expect(eventsFor(events, wed).map((e) => e.id), ['next', 'closed', 'open']);
  });

  test('並びは、今週末で終わるもの → 新着 → 会期の終わりが近い順。終わったものは出さない', () {
    final events = [
      testEvent('later', endsOn: DateTime(2024, 6, 30)),
      testEvent(
        'new',
        endsOn: DateTime(2024, 7, 31),
        addedOn: DateTime(2024, 4, 30),
      ),
      testEvent(
        'stale',
        endsOn: DateTime(2024, 7, 31),
        addedOn: DateTime(2024, 4, 29),
      ),
      testEvent('sunday', endsOn: DateTime(2024, 5, 5)),
      testEvent('ended', endsOn: DateTime(2024, 4, 30)),
    ];
    expect(eventsFor(events, wed).map((e) => e.id), [
      'sunday',
      'new',
      'later',
      'stale',
    ]);
    expect(eventsFor(events, wed, genre: EventGenre.music), isEmpty);
  });

  test('ホームには 3 件まで。今週末に開いているものが先で、足りなければ 2 週間のうちのもの', () {
    final events = [
      testEvent('next', startsOn: DateTime(2024, 5, 11)),
      testEvent('a'),
      testEvent('b', endsOn: DateTime(2024, 5, 20)),
      testEvent(
        'c',
        startsOn: DateTime(2024, 5, 9),
        endsOn: DateTime(2024, 5, 10),
      ),
    ];
    expect(homeEvents(events, wed).map((e) => e.id), ['b', 'a', 'c']);
  });

  test('行きたい場所にすると、名前はイベント名、位置と地域は会場、保存元は公式ページ、会期の終わりとイベントの ID を持つ', () {
    final p = placeFromEvent(
      testEvent('e1', genre: EventGenre.music),
      regionName: '東京都',
      id: 'p1',
      addedBy: 'me',
      now: wed,
    );
    expect(p.name, '企画展 e1');
    expect(p.tag, PlaceTag.sightseeing);
    expect(p.url, 'https://museum.example/e1');
    expect(p.address, '汐見区立美術館');
    expect(p.area, const PlaceArea(prefecture: '東京都', city: '江東区'));
    expect(p.eventId, 'e1');
    expect(p.endsOn, DateTime(2024, 5, 26));
    expect(savedEventIds([p]), {'e1'});
    // 会期の終わりの日のうちは、まだ終わっていない
    expect(p.endedBy(DateTime(2024, 5, 26, 23)), isFalse);
    expect(p.endedBy(DateTime(2024, 5, 27)), isTrue);
  });

  test('ジャンルから行きたい場所のタグ', () {
    expect(EventGenre.cafe.placeTag, PlaceTag.food);
    expect(EventGenre.shopping.placeTag, PlaceTag.shop);
    expect(EventGenre.nature.placeTag, PlaceTag.nature);
    expect(EventGenre.art.placeTag, PlaceTag.sightseeing);
  });
}
