import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/planning.dart';

void main() {
  final pair = Pair(
    id: 'p',
    members: const ['a', 'b'],
    names: const {'a': 'さき', 'b': 'けんた'},
    startedOn: DateTime(2024, 4, 1),
    inviteCode: 'ABC123',
  );

  Place place(String id, Set<String> hearts, DateTime createdAt) => Place(
    id: id,
    name: id,
    tag: PlaceTag.food,
    addedBy: 'a',
    createdAt: createdAt,
    hearts: hearts,
  );

  group('rankPlaces', () {
    test('マッチした場所が上、次にハートの数、同じなら新しい順', () {
      final ranked = rankPlaces([
        place('old-none', {}, DateTime(2024, 1, 1)),
        place('one', {'a'}, DateTime(2024, 1, 2)),
        place('match', {'a', 'b'}, DateTime(2024, 1, 1)),
        place('new-none', {}, DateTime(2024, 2, 1)),
      ], pair);
      expect(ranked.map((p) => p.id), ['match', 'one', 'new-none', 'old-none']);
    });

    test('相手が未参加ならマッチしない', () {
      final solo = Pair(
        id: 'p',
        members: const ['a'],
        names: const {'a': 'さき'},
        startedOn: DateTime(2024, 4, 1),
        inviteCode: 'X',
      );
      expect(place('x', {'a'}, DateTime(2024)).isMatchedIn(solo), isFalse);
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
    Plan plan(String id, DateTime d) =>
        Plan(id: id, title: id, date: d, createdBy: 'a');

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
      Plan(id: '1', title: '1', date: DateTime(2024, 5, 1), createdBy: 'a'),
      Plan(id: '2', title: '2', date: DateTime(2024, 5, 2), createdBy: 'a'),
      Plan(id: '3', title: '3', date: DateTime(2024, 5, 3), createdBy: 'a'),
      Plan(id: '4', title: '4', date: DateTime(2024, 5, 4), createdBy: 'a'),
    ];
    final memories = [
      Memory(
        id: 'm',
        title: 'm',
        date: DateTime(2024, 5, 1),
        createdBy: 'a',
        planId: '1',
      ),
    ];
    final r = plansAwaitingMemory(plans, memories, DateTime(2024, 5, 4));
    expect(r.map((p) => p.id), ['3', '2']);
  });

  group('memoriesOnThisDay', () {
    Memory memory(String id, DateTime d) =>
        Memory(id: id, title: id, date: d, createdBy: 'a');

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
    Plan plan(String id, String? placeId, DateTime date) =>
        Plan(id: id, title: id, date: date, createdBy: 'a', placeId: placeId);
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

    test('lastVisitAt は、その場所の思い出のいちばん新しい日', () {
      Memory m(String id, String placeId, DateTime date) => Memory(
        id: id,
        title: id,
        date: date,
        createdBy: 'a',
        placeIds: [placeId],
      );
      final memories = [
        m('1', 'x', DateTime(2023, 1, 1)),
        m('2', 'x', DateTime(2024, 2, 1)),
        m('3', 'y', DateTime(2024, 3, 1)),
      ];
      expect(lastVisitAt(memories, 'x'), DateTime(2024, 2, 1));
      expect(lastVisitAt(memories, 'z'), isNull);
    });

    test('findSamePlace は、名前 (空白と大文字・小文字を無視) か URL が同じ場所を返す', () {
      final places = [
        Place(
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
}
