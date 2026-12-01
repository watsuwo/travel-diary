// 週末の案の、読み方とホームのカードの決め方 (docs/DESIGN.md の「週末の案」)。
import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/data/firebase_weekend_service.dart';
import 'package:odekake_techo/data/weekend_service.dart';
import 'package:odekake_techo/domain/memory_views.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/notification_route.dart';
import 'package:odekake_techo/domain/weekend.dart';

/// サーバー (firebase/functions/src/suggestion/generate.ts) が書く案の形。
Map<String, Object?> suggestionJson({
  String date = '2024-05-04',
  String status = 'proposed',
  int skipCount = 0,
}) => {
  'date': date,
  'title': '清澄白河でアートとコーヒーの午後',
  'reasons': ['企画展が今週末で終わる'],
  'budgetText': '入場料 1人1,200円',
  'weatherSummary': '晴れ',
  'status': status,
  'skipCount': skipCount,
  'shownIds': ['event:e1'],
  'stops': [
    {
      'position': 0,
      'startsAt': '13:00',
      'name': '珈琲 汐見',
      'note': null,
      'walkMinutes': null,
      'isMain': false,
      'lat': 35.683,
      'lng': 139.8,
      'placeId': null,
      'spotId': 's-cafe',
      'eventId': null,
    },
    {
      'position': 1,
      'startsAt': '14:30',
      'name': '紙と光',
      'note': '今週末まで',
      'walkMinutes': 8,
      'isMain': true,
      'lat': 35.68,
      'lng': 139.8,
      'placeId': 'museum',
      'spotId': null,
      'eventId': 'e1',
    },
  ],
};

AppData pairData({List<Plan> plans = const []}) => AppData(
  uid: 'me',
  pair: Pair(
    id: 'pair',
    members: ['me', 'you'],
    names: {'me': 'さき', 'you': 'けんた'},
    startedOn: DateTime(2024, 4, 1),
    inviteCode: 'ABC234',
  ),
  plans: plans,
);

void main() {
  test('今週末の土曜は、月〜土はその週の土曜、日曜は前の日 (サーバーと同じ)', () {
    // 2024-04-29 は月曜
    for (var d = 29; d <= 34; d++) {
      expect(weekendSaturday(DateTime(2024, 4, d, 23)), DateTime(2024, 5, 4));
    }
    expect(weekendSaturday(DateTime(2024, 5, 5)), DateTime(2024, 5, 4));
    expect(weekendSaturday(DateTime(2024, 5, 6)), DateTime(2024, 5, 11));
  });

  test('案を読む。形が違えば案はないものとし、読めない場所は除く', () {
    final s = WeekendSuggestion.tryParse('2024-05-04', suggestionJson())!;
    expect(s.date, DateTime(2024, 5, 4));
    expect(
      [for (final p in s.stops) '${p.startsAt} ${p.name}'],
      ['13:00 珈琲 汐見', '14:30 紙と光'],
    );
    expect(s.stops[1].walkMinutes, 8);
    expect(s.stops[1].isMain, isTrue);
    expect(s.stops[1].location, const PlaceLocation(35.68, 139.8));
    expect(s.canSkip, isTrue);
    expect(
      WeekendSuggestion.tryParse('w', suggestionJson(skipCount: 5))!.canSkip,
      isFalse,
    );
    final accepted = WeekendSuggestion.tryParse(
      'w',
      suggestionJson(status: 'accepted'),
    )!;
    expect(accepted.accepted, isTrue);
    expect(accepted.canSkip, isFalse);

    expect(WeekendSuggestion.tryParse('w', null), isNull);
    expect(
      WeekendSuggestion.tryParse('w', {'date': 'x', 'title': 't'}),
      isNull,
    );
    expect(
      WeekendSuggestion.tryParse('w', {
        ...suggestionJson(),
        'stops': <Object?>[],
      }),
      isNull,
      reason: '場所がなければ出さない',
    );
    expect(
      PlanStop.listFromJson([
        {'startsAt': '13:00'},
        'x',
        {'startsAt': '13:00', 'name': 'ok'},
      ]).map((s) => s.name),
      ['ok'],
    );
  });

  test('設定に駅の位置 (stationLat・stationLng) があれば読む。片方だけ・数でなければ null', () {
    Map<String, Object?> json(Object? lat, Object? lng) => {
      'active': true,
      'stationId': 'kiyosumi',
      'stationName': '清澄白河',
      'stationLat': lat,
      'stationLng': lng,
    };
    final s = WeekendSettings.tryParse(json(35.6823, 139.7985))!;
    expect(s.stationLocation, const PlaceLocation(35.6823, 139.7985));
    expect(
      WeekendSettings.tryParse(json(35.6823, null))!.stationLocation,
      isNull,
    );
    expect(WeekendSettings.tryParse(json('x', 139.7))!.stationLocation, isNull);
  });

  test('設定を読む。知らない好きな過ごし方は除く', () {
    final s = WeekendSettings.tryParse({
      'active': true,
      'stationId': 'kiyosumi',
      'stationName': '清澄白河',
      'genres': {
        'me': ['art', 'cafe', 'date'],
        'you': 'food',
      },
    })!;
    expect(s.active, isTrue);
    expect(s.stationLocation, isNull);
    expect(s.genres, {
      'me': [Genre.art, Genre.cafe],
    });
    expect(WeekendSettings.tryParse(null), isNull);
    expect(WeekendSettings.tryParse({'active': true}), isNull);
  });

  test('案から作った予定は 3 か所と位置を持つ。アプリで作った予定には書かない', () {
    final json = {
      'id': 'p1',
      'title': '清澄白河の午後',
      'date': '2024-05-04',
      'createdBy': 'you',
      'createdAt': '2024-05-01T10:00:00.000',
      'updatedAt': '2024-05-01T10:00:00.000',
      'placeIds': <String>[],
      'address': '',
      'stops': suggestionJson()['stops'],
      'lat': 35.68,
      'lng': 139.8,
      'suggestionId': '2024-05-04',
    };
    final plan = Plan.fromJson(json);
    expect(plan.stops, hasLength(2));
    expect(plan.location, const PlaceLocation(35.68, 139.8));
    expect(plan.suggestionId, '2024-05-04');
    // 端末の中に保存しても、同じものに戻る
    final again = Plan.fromJson(plan.toJson());
    expect(
      again.stops.map((s) => s.toJson()),
      plan.stops.map((s) => s.toJson()),
    );
    expect(again.location, plan.location);

    // アプリで作った予定は、週末の案の項目を書かない (ルールがアプリから足すのを拒む)
    final mine = Plan(
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      id: 'p2',
      title: '海辺のカフェ',
      date: DateTime(2024, 5, 4),
      createdBy: 'me',
    ).toJson();
    expect(mine.keys, isNot(contains('stops')));
    expect(mine.keys, isNot(contains('lat')));
    expect(mine.keys, isNot(contains('suggestionId')));
    // 書き戻しても、週末の案の項目は空
    expect(Plan.fromJson(mine).stops, isEmpty);
  });

  group('ホームの週末の案のカード', () {
    final settings = WeekendSettings(
      active: true,
      stationId: 'kiyosumi',
      stationName: '清澄白河',
      genres: {
        'me': [Genre.art],
      },
    );
    final suggestion = WeekendSuggestion.tryParse(
      '2024-05-04',
      suggestionJson(),
    )!;
    final wed = DateTime(2024, 5, 1, 10);

    WeekendCard? card(
      WeekendState state, {
      AppData? data,
      DateTime? today,
      bool snoozed = false,
    }) => weekendCardFor(
      state: state,
      data: data ?? pairData(),
      today: today ?? wed,
      introSnoozed: snoozed,
    );

    test('まだ設定していなければ ①。相手が加わる前・「あとで」で閉じたあとは出さない', () {
      expect(card(const WeekendState()), WeekendCard.intro);
      expect(card(const WeekendState(), snoozed: true), isNull);
      final solo = AppData(
        uid: 'me',
        pair: Pair(
          id: 'pair',
          members: ['me'],
          names: {'me': 'さき'},
          startedOn: DateTime(2024, 4, 1),
          inviteCode: 'ABC234',
        ),
      );
      expect(card(const WeekendState(), data: solo), isNull);
    });

    test('今週末の案があれば ②。相手だけ好きな過ごし方を選んでいたら ③ も', () {
      expect(
        card(WeekendState(settings: settings, suggestion: suggestion)),
        WeekendCard.suggestion,
      );
      final onlyPartner = WeekendSettings(
        active: true,
        stationId: 'kiyosumi',
        stationName: '清澄白河',
        genres: {
          'you': [Genre.food],
        },
      );
      expect(
        card(WeekendState(settings: onlyPartner, suggestion: suggestion)),
        WeekendCard.suggestionAskGenres,
      );
    });

    test('案がない週・決めたあと・止めたあと・今週末に予定があるとき・案の日が過ぎたら出さない', () {
      expect(card(WeekendState(settings: settings)), isNull);
      final accepted = WeekendSuggestion.tryParse(
        '2024-05-04',
        suggestionJson(status: 'accepted'),
      );
      expect(
        card(WeekendState(settings: settings, suggestion: accepted)),
        isNull,
      );
      final stopped = WeekendSettings(
        active: false,
        stationId: 'kiyosumi',
        stationName: '清澄白河',
      );
      expect(
        card(WeekendState(settings: stopped, suggestion: suggestion)),
        isNull,
      );
      final planned = pairData(
        plans: [
          Plan(
            createdAt: DateTime(2024),
            updatedAt: DateTime(2024),
            id: 'p',
            title: '海辺のカフェ',
            date: DateTime(2024, 5, 5),
            createdBy: 'you',
          ),
        ],
      );
      expect(
        card(
          WeekendState(settings: settings, suggestion: suggestion),
          data: planned,
        ),
        isNull,
      );
      expect(
        card(
          WeekendState(settings: settings, suggestion: suggestion),
          today: DateTime(2024, 5, 5, 9),
        ),
        isNull,
        reason: '土曜の案は、日曜には出さない',
      );
    });
  });

  test('思い出マップは、行きたい場所の位置がなければ、案から作った予定の位置に置く', () {
    final plan = Plan.fromJson({
      'id': 'plan1',
      'title': '清澄白河の午後',
      'date': '2024-05-04',
      'createdAt': '2024-05-01T10:00:00.000',
      'updatedAt': '2024-05-01T10:00:00.000',
      'stops': suggestionJson()['stops'],
      'lat': 35.68,
      'lng': 139.8,
    });
    Memory memory(
      String id, {
      String? planId,
      List<String> placeIds = const [],
    }) => Memory(
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      id: id,
      title: id,
      date: DateTime(2024, 5, 4),
      createdBy: 'me',
      planId: planId,
      placeIds: placeIds,
    );
    final cafe = Place(
      updatedAt: DateTime(2024),
      id: 'cafe',
      name: '海辺のカフェ',
      tag: PlaceTag.food,
      addedBy: 'me',
      createdAt: DateTime(2024),
      location: const PlaceLocation(35.3, 139.5),
    );
    final (:pins, :unplaced) = memoryPins(
      [
        memory('m1', planId: 'plan1'),
        memory('m2', planId: 'plan1', placeIds: ['cafe']),
        memory('m3', planId: 'gone'),
      ],
      [cafe],
      plans: [plan],
    );
    expect(
      {for (final p in pins) p.id: p.name},
      {'plan:plan1': '紙と光', 'cafe': '海辺のカフェ'},
    );
    expect(
      pins.firstWhere((p) => p.id == 'plan:plan1').location,
      plan.location,
    );
    expect(unplaced, 1);
    // 写真の候補も同じく、行きたい場所の位置、なければ予定の位置
    expect(plan.locationWith(null), plan.location);
    expect(plan.locationWith(cafe), cafe.location);
  });

  test('1 回で何か所も回った思い出は、行った場所ごとのピンに入る', () {
    Place at(String id, String name, double lat) => Place(
      updatedAt: DateTime(2024),
      id: id,
      name: name,
      tag: PlaceTag.other,
      addedBy: 'me',
      createdAt: DateTime(2024),
      location: PlaceLocation(lat, 139.5),
    );
    final m = Memory(
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      id: 'm',
      title: '江の島',
      date: DateTime(2024, 5, 4),
      createdBy: 'me',
      placeIds: const ['a', 'b', 'gone'],
    );
    final (:pins, :unplaced) = memoryPins(
      [m],
      [at('a', 'カフェ', 35.3), at('b', '水族館', 35.3)],
    );
    expect({for (final p in pins) p.id}, {'a', 'b'});
    expect(pins.every((p) => p.memories.single.id == 'm'), isTrue);
    expect(unplaced, 0);
  });

  test('サーバーの返り値・エラーのコードを、画面で分ける結果にする', () {
    expect(skipOutcomeFromKind('created'), SkipOutcome.changed);
    expect(skipOutcomeFromKind('noCandidates'), SkipOutcome.noCandidates);
    expect(skipOutcomeFromKind('noFreeDay'), SkipOutcome.noCandidates);
    expect(skipOutcomeFromKind('skipLimit'), SkipOutcome.limitReached);
    expect(skipOutcomeFromKind('existing'), SkipOutcome.unchanged);
    expect(skipOutcomeFromKind(null), SkipOutcome.unchanged);
    expect(weekendErrorFromCode('resource-exhausted'), WeekendError.tooMany);
    expect(
      weekendErrorFromCode('failed-precondition'),
      WeekendError.notAllowed,
    );
    expect(weekendErrorFromCode('not-found'), WeekendError.notFound);
    expect(weekendErrorFromCode('unavailable'), WeekendError.unavailable);
    // 駅の読みはひらがなで持つ
    expect(normalizeStationQuery(' キヨスミ '), 'きよすみ');
    expect(normalizeStationQuery('清澄'), '清澄');
  });

  test('通知の行き先 weekend は 12 週末の案', () {
    expect(NotificationRoute.parse('weekend'), isA<WeekendRoute>());
  });
}
