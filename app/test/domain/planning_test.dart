import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/planning.dart';

void main() {
  Place place(String id, DateTime createdAt) => Place(
    updatedAt: createdAt,
    id: id,
    name: id,
    tag: PlaceTag.food,
    addedBy: 'a',
    createdAt: createdAt,
  );

  group('rankPlaces', () {
    test('新しく保存した順', () {
      final ranked = rankPlaces([
        place('old', DateTime(2024, 1, 1)),
        place('mid', DateTime(2024, 1, 2)),
        place('new', DateTime(2024, 2, 1)),
      ]);
      expect(ranked.map((p) => p.id), ['new', 'mid', 'old']);
    });
  });

  group('suggestDates', () {
    // 2024-05-01 は水曜
    final today = DateTime(2024, 5, 1);

    test('翌日以降の週末を 3 つ', () {
      expect(suggestDates(today, {}), [
        DateTime(2024, 5, 4),
        DateTime(2024, 5, 5),
        DateTime(2024, 5, 11),
      ]);
    });

    test('予定のある日は飛ばす', () {
      expect(suggestDates(today, {DateTime(2024, 5, 4, 10)}), [
        DateTime(2024, 5, 5),
        DateTime(2024, 5, 11),
        DateTime(2024, 5, 12),
      ]);
    });

    test('週末がすべて埋まっていれば平日も含める', () {
      final busy = <DateTime>{
        for (var i = 1; i <= 14; i++)
          if (DateTime(2024, 5, 1 + i).weekday >= DateTime.saturday)
            DateTime(2024, 5, 1 + i),
      };
      final r = suggestDates(today, busy, searchDays: 14);
      expect(r, [
        DateTime(2024, 5, 2),
        DateTime(2024, 5, 3),
        DateTime(2024, 5, 6),
      ]);
    });
  });

  group('nextPlan', () {
    Plan plan(String id, DateTime d) => Plan(
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      id: id,
      title: id,
      date: d,
      createdBy: 'a',
    );

    test('今日を含めて、いちばん近い予定', () {
      final today = DateTime(2024, 5, 3, 20);
      final r = nextPlan([
        plan('past', DateTime(2024, 5, 2)),
        plan('later', DateTime(2024, 5, 10)),
        plan('today', DateTime(2024, 5, 3)),
      ], today);
      expect(r?.id, 'today');
    });

    test('なければ null', () {
      expect(
        nextPlan([plan('past', DateTime(2024, 5, 2))], DateTime(2024, 5, 3)),
        isNull,
      );
    });
  });

  test('plansAwaitingMemory: 終わって思い出にしていない予定を新しい順に', () {
    final plans = [
      Plan(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: '1',
        title: '1',
        date: DateTime(2024, 5, 1),
        createdBy: 'a',
      ),
      Plan(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: '2',
        title: '2',
        date: DateTime(2024, 5, 2),
        createdBy: 'a',
      ),
      Plan(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: '3',
        title: '3',
        date: DateTime(2024, 5, 3),
        createdBy: 'a',
      ),
      Plan(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: '4',
        title: '4',
        date: DateTime(2024, 5, 4),
        createdBy: 'a',
      ),
    ];
    final memories = [
      Memory(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'm',
        title: 'm',
        date: DateTime(2024, 5, 1),
        createdBy: 'a',
        planId: '1',
      ),
    ];
    final r = plansAwaitingMemory(
      plans,
      memories,
      DateTime(2024, 5, 4),
      skipped: const {},
    );
    expect(r.map((p) => p.id), ['3', '2']);
  });

  test('plansAwaitingMemory: 2 週間より前の予定と、「行かなかった」を押した予定は出さない', () {
    Plan plan(String id, DateTime d) => Plan(
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      id: id,
      title: id,
      date: d,
      createdBy: 'a',
    );
    final plans = [
      plan('old', DateTime(2024, 4, 19)),
      plan('edge', DateTime(2024, 4, 20)),
      plan('skip', DateTime(2024, 5, 2)),
      plan('yes', DateTime(2024, 5, 3)),
    ];
    final r = plansAwaitingMemory(
      plans,
      const [],
      DateTime(2024, 5, 4),
      skipped: {'skip'},
    );
    expect(r.map((p) => p.id), ['yes', 'edge']);
  });

  test('予定の並び: 日付の順、同じ日は開始時刻の順で、時刻のない予定は最後', () {
    Plan plan(String id, int day, [String? time]) => Plan(
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      id: id,
      title: id,
      date: DateTime(2024, 5, day),
      createdBy: 'a',
      startTime: time,
    );
    final sorted = [
      plan('none', 4),
      plan('late', 4, '18:00'),
      plan('next', 5, '09:00'),
      plan('early', 4, '10:30'),
    ]..sort(comparePlans);
    expect(sorted.map((p) => p.id), ['early', 'late', 'none', 'next']);
    expect(nextPlan(sorted, DateTime(2024, 5, 4))!.id, 'early');
    // 時刻は "HH:mm" だけ読む
    expect(
      Plan.fromJson({
        'id': 'p',
        'title': 't',
        'date': '2024-05-04',
        'endDate': '2024-05-04',
        'createdAt': '2024-05-01T10:00:00.000',
        'updatedAt': '2024-05-01T10:00:00.000',
        'startTime': '9:30',
      }).startTime,
      isNull,
    );
    expect(Plan.fromJson(plan('x', 4, '09:30').toJson()).startTime, '09:30');
  });

  test('予定の並び: 日付も時刻も同じなら、作った時刻の古い順 (時刻のない予定どうしも)', () {
    Plan plan(String id, DateTime createdAt, [String? time]) => Plan(
      createdAt: createdAt,
      updatedAt: createdAt,
      id: id,
      title: id,
      date: DateTime(2024, 5, 4),
      createdBy: 'a',
      startTime: time,
    );
    final sorted = [
      plan('none-new', DateTime(2024, 5, 3, 12)),
      plan('timed', DateTime(2024, 5, 3, 13), '10:00'),
      plan('none-old', DateTime(2024, 5, 1, 12)),
      plan('timed-old', DateTime(2024, 5, 1, 9), '10:00'),
      plan('none-mid', DateTime(2024, 5, 2, 12)),
    ]..sort(comparePlans);
    expect(sorted.map((p) => p.id), [
      'timed-old',
      'timed',
      'none-old',
      'none-mid',
      'none-new',
    ]);
  });

  group('懐かしむ', () {
    Memory m(String id, DateTime d, {String by = 'a', DateTime? createdAt}) =>
        Memory(
          createdAt: createdAt ?? d,
          updatedAt: DateTime(2024),
          id: id,
          title: id,
          date: d,
          createdBy: by,
        );

    test('1 か月前・半年前・n 年前の同じ日の思い出を、近い順に出す', () {
      final r = lookBackMemories([
        m('1m', DateTime(2024, 4, 4)),
        m('6m', DateTime(2023, 11, 4)),
        m('1y', DateTime(2023, 5, 4)),
        m('other', DateTime(2024, 4, 5)),
      ], DateTime(2024, 5, 4));
      expect(r.map((e) => e.memory.id), ['1m', '6m', '1y']);
      expect(r.first.ago, isA<MonthsAgo>());
      expect((r.last.ago as YearsAgo).years, 1);
    });

    test('その月にその日がなければ、月の懐かしむは出さない (3/31 の 1 か月前)', () {
      expect(
        lookBackMemories([m('x', DateTime(2024, 3, 2))], DateTime(2024, 3, 31)),
        isEmpty,
      );
    });

    test('思い出から: 1 週間より前の思い出から、日ごとに 1 つ (同じ日は同じもの)', () {
      final today = DateTime(2024, 5, 4);
      final ms = [
        m('a', DateTime(2024, 4, 1)),
        m('b', DateTime(2024, 3, 1)),
        m('recent', DateTime(2024, 5, 1)),
      ];
      final pick = memoryOfTheDay(ms, today);
      expect(pick, isNotNull);
      expect(pick!.id, isNot('recent'));
      expect(memoryOfTheDay(ms, today)!.id, pick.id);
      expect(
        memoryOfTheDay([m('recent', DateTime(2024, 5, 1))], today),
        isNull,
      );
    });

    test('写真を足す: 相手がこの 2 週間に残した思い出だけ。閉じたものは出さない', () {
      final today = DateTime(2024, 5, 4);
      final r = partnerMemoriesForPhotos(
        [
          m('mine', DateTime(2024, 5, 3)),
          m('theirs', DateTime(2024, 5, 3), by: 'b'),
          m('old', DateTime(2024, 4, 1), by: 'b'),
          m('closed', DateTime(2024, 5, 2), by: 'b'),
          // 去年の旅行を昨日残した。思い出の日ではなく、残した日で数える
          m(
            'lastYear',
            DateTime(2023, 8, 10),
            by: 'b',
            createdAt: DateTime(2024, 5, 3, 21),
          ),
        ],
        'a',
        today,
        dismissed: {'closed'},
      );
      expect(r.map((e) => e.id), ['lastYear', 'theirs']);
    });
  });

  group('memoriesOnThisDay', () {
    Memory memory(String id, DateTime d) => Memory(
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      id: id,
      title: id,
      date: d,
      createdBy: 'a',
    );

    test('前の年の同じ月日だけ、新しい年から', () {
      final r = memoriesOnThisDay([
        memory('2022', DateTime(2022, 5, 3)),
        memory('2023', DateTime(2023, 5, 3)),
        memory('this-year', DateTime(2024, 5, 3)),
        memory('other-day', DateTime(2023, 5, 4)),
      ], DateTime(2024, 5, 3));
      expect(r.map((m) => m.id), ['2023', '2022']);
    });

    test('2/29 の思い出は、うるう年でない年は 2/28 に出る', () {
      final m = memory('leap', DateTime(2024, 2, 29));
      expect(memoriesOnThisDay([m], DateTime(2025, 2, 28)), [m]);
      expect(memoriesOnThisDay([m], DateTime(2025, 3, 1)), isEmpty);
      expect(memoriesOnThisDay([m], DateTime(2028, 2, 29)), [m]);
      expect(memoriesOnThisDay([m], DateTime(2028, 2, 28)), isEmpty);
    });
  });

  group('行きたい場所の状態', () {
    Plan plan(String id, String? placeId, DateTime date) => Plan(
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      id: id,
      title: id,
      date: date,
      createdBy: 'a',
      placeIds: [?placeId],
    );
    final today = DateTime(2024, 5, 1, 10);

    test('upcomingPlanAt は、その場所の今日以降でいちばん近い予定', () {
      final plans = [
        plan('past', 'x', DateTime(2024, 4, 20)),
        plan('later', 'x', DateTime(2024, 6, 1)),
        plan('soon', 'x', DateTime(2024, 5, 1)),
        plan('other', 'y', DateTime(2024, 5, 2)),
      ];
      expect(upcomingPlanAt(plans, 'x', today)?.id, 'soon');
      expect(upcomingPlanAt(plans, 'z', today), isNull);
    });

    test('行った日は、思い出の日と過ぎた予定の日。「行かなかった」の予定と、今日からの予定は数えない', () {
      Memory m(String id, String placeId, DateTime date, {String? planId}) =>
          Memory(
            createdAt: DateTime(2024),
            updatedAt: DateTime(2024),
            id: id,
            title: id,
            date: date,
            createdBy: 'a',
            placeIds: [placeId],
            planId: planId,
          );
      Plan p(String id, String placeId, DateTime date) => Plan(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: id,
        title: id,
        date: date,
        createdBy: 'a',
        placeIds: [placeId],
      );
      final today = DateTime(2024, 5, 1, 10);
      final memories = [
        m('1', 'x', DateTime(2023, 1, 1)),
        m('2', 'x', DateTime(2024, 2, 1), planId: 'feb'),
        m('3', 'y', DateTime(2024, 3, 1)),
      ];
      final plans = [
        p('feb', 'x', DateTime(2024, 2, 1)), // 思い出にした予定 (同じ日は 1 回)
        p('apr', 'x', DateTime(2024, 4, 20)), // 思い出にしていない過ぎた予定
        p('skip', 'x', DateTime(2024, 4, 25)), // 行かなかった
        p('today', 'x', DateTime(2024, 5, 1)), // 今日はまだ行った日にしない
        p('z', 'z', DateTime(2024, 4, 1)), // 予定だけで行った場所
      ];
      expect(visitDates(plans, memories, 'x', today, skipped: {'skip'}), [
        DateTime(2024, 4, 20),
        DateTime(2024, 2, 1),
        DateTime(2023, 1, 1),
      ]);
      expect(
        lastVisitAt(plans, memories, 'z', today, skipped: const {}),
        DateTime(2024, 4, 1),
      );
      expect(
        lastVisitAt(plans, memories, 'w', today, skipped: const {}),
        isNull,
      );
      expect(
        pastPlanAwaitingMemory(
          plans,
          memories,
          'x',
          today,
          skipped: {'skip'},
        )?.id,
        'apr',
      );
      expect(
        pastPlanAwaitingMemory(plans, memories, 'y', today, skipped: const {}),
        isNull,
      );
    });

    test('findSamePlace は、名前 (空白と大文字・小文字を無視) か URL が同じ場所を返す', () {
      final places = [
        Place(
          updatedAt: DateTime(2024),
          id: 'cafe',
          name: 'Cafe Futari',
          tag: PlaceTag.food,
          addedBy: 'a',
          createdAt: DateTime(2024),
          url: 'https://example.com/cafe',
        ),
      ];
      expect(findSamePlace(places, name: ' cafe futari ')?.id, 'cafe');
      expect(
        findSamePlace(
          places,
          name: '別の名前',
          url: 'https://example.com/cafe',
        )?.id,
        'cafe',
      );
      expect(findSamePlace(places, name: '別の名前'), isNull);
      // URL が空どうしは同じとみなさない
      expect(findSamePlace(places, name: '別', url: ''), isNull);
    });
  });

  test('placeVisits は、場所ごとの upcomingPlanAt・lastVisitAt と同じ結果になる', () {
    final rnd = Random(7);
    final today = DateTime(2024, 5, 10);
    final ids = ['a', 'b', 'c', 'd', 'e'];
    List<String> some() => [
      for (final id in ids)
        if (rnd.nextInt(3) == 0) id,
    ];
    DateTime day() => today.add(Duration(days: rnd.nextInt(40) - 20));
    for (var round = 0; round < 50; round++) {
      final plans = [
        for (var i = 0; i < 12; i++)
          Plan(
            id: 'p$i',
            title: 'p$i',
            date: day(),
            createdBy: 'a',
            createdAt: DateTime(2024, 1, 1, 0, i),
            updatedAt: DateTime(2024),
            placeIds: some(),
            startTime: rnd.nextBool() ? '1${rnd.nextInt(10)}:00' : null,
          ),
      ];
      final memories = [
        for (var i = 0; i < 8; i++)
          Memory(
            id: 'm$i',
            title: 'm$i',
            date: day(),
            createdBy: 'a',
            createdAt: DateTime(2024),
            updatedAt: DateTime(2024),
            placeIds: some(),
          ),
      ];
      final skipped = {
        for (final p in plans)
          if (rnd.nextInt(4) == 0) p.id,
      };
      final visits = placeVisits(plans, memories, today, skipped: skipped);
      for (final id in [...ids, 'none']) {
        final v = visits[id] ?? PlaceVisit.none;
        expect(
          v.upcoming,
          upcomingPlanAt(plans, id, today),
          reason: '$round $id',
        );
        expect(
          v.lastVisit,
          lastVisitAt(plans, memories, id, today, skipped: skipped),
          reason: '$round $id',
        );
      }
    }
  });

  group('何日も続く予定', () {
    Plan trip(DateTime date, DateTime end) => Plan(
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      id: 'trip',
      title: '京都旅行',
      date: date,
      endDate: end,
      createdBy: 'a',
      placeIds: ['kyoto'],
    );
    final p = trip(DateTime(2024, 4, 29), DateTime(2024, 5, 2));

    test('期間の日・日数・含むか (月をまたいでも)', () {
      expect(p.multiDay, isTrue);
      expect(p.dayCount, 4);
      expect(p.days, [
        DateTime(2024, 4, 29),
        DateTime(2024, 4, 30),
        DateTime(2024, 5, 1),
        DateTime(2024, 5, 2),
      ]);
      expect(p.covers(DateTime(2024, 5, 1, 23)), isTrue);
      expect(p.covers(DateTime(2024, 5, 3)), isFalse);
      expect(Plan.fromJson(p.toJson()).lastDay, DateTime(2024, 5, 2));
      expect(planDayCount(DateTime(2024, 12, 25), DateTime(2025, 1, 7)), 14);
    });

    test('始まってから最後の日までは、次の予定・行く予定。最後の日が過ぎたら行った・思い出にする？', () {
      final during = DateTime(2024, 5, 1);
      expect(nextPlan([p], during)?.id, 'trip');
      expect(planDaysUntil(p, during), 0);
      expect(planDaysUntil(p, DateTime(2024, 4, 27)), 2);
      expect(upcomingPlanAt([p], 'kyoto', during)?.id, 'trip');
      expect(plansAwaitingMemory([p], [], during, skipped: {}), isEmpty);

      final after = DateTime(2024, 5, 3);
      expect(nextPlan([p], after), isNull);
      expect(
        plansAwaitingMemory([p], [], after, skipped: {}).single.id,
        'trip',
      );
      expect(visitDates([p], [], 'kyoto', after, skipped: {}), [
        DateTime(2024, 4, 29),
      ]);
      // 思い出にする？は、最後の日から 14 日まで
      expect(
        plansAwaitingMemory([p], [], DateTime(2024, 5, 16), skipped: {}),
        hasLength(1),
      );
      expect(
        plansAwaitingMemory([p], [], DateTime(2024, 5, 17), skipped: {}),
        isEmpty,
      );
    });
  });

  test('個人の予定 (owner) は、おでかけに数えない (次のおでかけ・思い出にする？)', () {
    Plan p(String id, DateTime d, {String? owner}) => Plan(
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      id: id,
      title: id,
      date: d,
      createdBy: 'me',
      owner: owner,
    );
    final today = DateTime(2024, 5, 10);
    final plans = [
      p('dentist', DateTime(2024, 5, 11), owner: 'me'),
      p('aquarium', DateTime(2024, 5, 12)),
      p('work', DateTime(2024, 5, 8), owner: 'you'),
      p('zoo', DateTime(2024, 5, 7)),
    ];
    expect(outings(plans).map((x) => x.id), ['aquarium', 'zoo']);
    expect(nextPlan(outings(plans), today)?.id, 'aquarium');
    expect(
      plansAwaitingMemory(
        plans,
        const [],
        today,
        skipped: const {},
      ).map((x) => x.id),
      ['zoo'],
    );
    // 空き日の提案では、個人の予定の日も予定のある日として外す (呼ぶ側が全部の予定の日を渡す)
    final busy = {for (final x in plans) ...x.days};
    expect(suggestDates(DateTime(2024, 5, 10), busy, count: 1), [
      DateTime(2024, 5, 18),
    ]);
  });
}
