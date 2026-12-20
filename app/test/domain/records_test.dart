// おでかけの記録 (docs/DESIGN.md の「09 おでかけの記録」)。
import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/records.dart';

Place place(
  String id, {
  String? pref,
  String city = '',
  PlaceTag? tag,
  PlaceLocation? at,
}) => Place(
  id: id,
  name: id,
  tag: tag,
  addedBy: 'me',
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
  area: pref == null ? null : PlaceArea(prefecture: pref, city: city),
  location: at,
);

Memory memory(
  String id,
  DateTime date, {
  DateTime? endDate,
  List<String> placeIds = const [],
  List<String> photos = const [],
  String? planId,
}) => Memory(
  id: id,
  title: id,
  date: date,
  endDate: endDate,
  createdBy: 'me',
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
  placeIds: placeIds,
  photos: photos,
  planId: planId,
);

Plan plan(
  String id,
  DateTime date, {
  List<String> placeIds = const [],
  bool skipped = false,
}) => Plan(
  id: id,
  title: id,
  date: date,
  createdBy: 'me',
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
  placeIds: placeIds,
  skipped: skipped,
);

void main() {
  group('prefectureOf', () {
    test('47 都道府県が重ならずに地図に並ぶ', () {
      expect(prefectures, hasLength(47));
      expect({for (final p in prefectures) (p.col, p.row)}, hasLength(47));
      for (final p in prefectures) {
        expect(p.col, inInclusiveRange(0, prefectureMapColumns - 1));
        expect(p.row, inInclusiveRange(0, prefectureMapRows - 1));
      }
    });

    test('日本語・英語・長音の記号・接尾辞のちがう書き方を読む', () {
      for (final (raw, code) in [
        ('東京都', 13),
        ('東京', 13),
        ('京都府', 26),
        ('京都', 26),
        ('北海道', 1),
        ('Tokyo', 13),
        ('Tōkyō-to', 13),
        ('Osaka Prefecture', 27),
        ('Hyōgo', 28),
        ('kochi-ken', 39),
        (' 神奈川県 ', 14),
      ]) {
        expect(prefectureOf(raw)?.code, code, reason: raw);
      }
    });

    test('日本の外や読めない名前は null', () {
      expect(prefectureOf('Hawaii'), isNull);
      expect(prefectureOf('ソウル特別市'), isNull);
      expect(prefectureOf(''), isNull);
    });
  });

  group('outings', () {
    final today = DateTime(2026, 12, 17);
    final places = [place('a'), place('b')];

    test('思い出と、過ぎた予定を数える。行かなかった予定・これからの予定・思い出にした予定は数えない', () {
      final list = outings(
        memories: [
          memory(
            'm',
            DateTime(2026, 5, 1),
            planId: 'p1',
            placeIds: ['a', 'gone'],
          ),
        ],
        plans: [
          plan('p1', DateTime(2026, 5, 1)),
          plan('p2', DateTime(2026, 6, 1), placeIds: ['b']),
          plan('skip', DateTime(2026, 7, 1), skipped: true),
          plan('today', today),
          plan('later', DateTime(2027)),
        ],
        places: places,
        today: today,
      );
      expect([for (final o in list) o.title], ['m', 'p2']);
      // 消えた場所は入れない
      expect([for (final p in list.first.places) p.id], ['a']);
    });
  });

  group('outingRecord', () {
    final places = [
      place(
        'shibuya',
        pref: '東京都',
        city: '渋谷区',
        tag: PlaceTag.food,
        at: const PlaceLocation(35.66, 139.70),
      ),
      place('meguro', pref: 'Tokyo', city: '目黒区', tag: PlaceTag.food),
      place(
        'kamakura',
        pref: '神奈川県',
        city: '鎌倉市',
        tag: PlaceTag.nature,
        at: const PlaceLocation(35.32, 139.55),
      ),
      place('kyoto', pref: '京都府', city: '京都市', tag: PlaceTag.trip),
      place('hawaii', pref: 'Hawaii', city: 'Honolulu'),
      place('nowhere'),
    ];
    List<Outing> all() => outings(
      memories: [
        memory('2025 鎌倉', DateTime(2025, 3, 1), placeIds: ['kamakura']),
        memory(
          '年越し',
          DateTime(2025, 12, 31),
          endDate: DateTime(2026, 1, 2),
          placeIds: ['kyoto'],
          photos: ['1', '2'],
        ),
        memory(
          '渋谷',
          DateTime(2026, 2, 1),
          placeIds: ['shibuya', 'meguro'],
          photos: ['1', '2', '3'],
        ),
        memory('鎌倉', DateTime(2026, 2, 14), placeIds: ['kamakura']),
        memory('ハワイ', DateTime(2026, 8, 10), placeIds: ['hawaii', 'nowhere']),
      ],
      plans: [
        plan('渋谷また', DateTime(2026, 9, 1), placeIds: ['shibuya']),
      ],
      places: places,
      today: DateTime(2026, 12, 17),
    );

    test('これまでのすべて', () {
      final r = outingRecord(all());
      expect(r.outingCount, 6);
      // 年越しは 3 日
      expect(r.dayCount, 8);
      expect(r.photoCount, 5);
      expect(r.prefectureCodes, {13, 14, 26});
      expect(r.newPrefectureCodes, isEmpty);
      expect(
        [for (final a in r.areas) a.name],
        ['東京都', '神奈川県', '京都府', 'Hawaii'],
      );
      expect(r.areas.first.cities, ['渋谷区', '目黒区']);
      expect(r.areas.last.prefecture, isNull);
      expect(r.cityCount, 5);
      expect(
        [for (final o in r.outings) o.title],
        ['2025 鎌倉', '年越し', '渋谷', '鎌倉', 'ハワイ', '渋谷また'],
      );
    });

    test('年の記録。年をまたいだおでかけは、その年の日だけを数え、はじめて行った都道府県を分ける', () {
      final r = outingRecord(all(), year: 2026);
      expect(r.outingCount, 5);
      // 1/1・1/2 の 2 日と、2/1・2/14・8/10・9/1
      expect(r.dayCount, 6);
      expect(r.prefectureCodes, {13, 14, 26});
      // 京都は 2025/12/31 に始まったおでかけで行ったので、2026 のはじめてではない
      expect(r.newPrefectureCodes, {13});
      expect(r.outings.first.title, '年越し');
      expect(r.outings.last.title, '渋谷また');
    });

    test('行った場所は、最後に行った日の新しい順に、そこへ行ったおでかけ (新しい順) とまとめる', () {
      final r = outingRecord(all());
      expect(
        [for (final v in r.places) v.place.id],
        ['shibuya', 'hawaii', 'nowhere', 'kamakura', 'meguro', 'kyoto'],
      );
      expect([for (final o in r.places.first.outings) o.title], ['渋谷また', '渋谷']);
      // 地図には、位置の決まった場所だけ
      expect(
        [for (final v in r.placesOnMap) v.place.id],
        ['shibuya', 'kamakura'],
      );
      // 年の記録では、その年のおでかけだけ
      final y = outingRecord(all(), year: 2025);
      expect([for (final v in y.places) v.place.id], ['kyoto', 'kamakura']);
      expect([for (final o in y.places.last.outings) o.title], ['2025 鎌倉']);
    });

    test('年は新しい順で、年をまたいだおでかけはどちらの年にも入る', () {
      expect(outingYears(all()), [2026, 2025]);
    });
  });

  group('yearInReviewToShow', () {
    final list = [
      Outing(
        date: DateTime(2026, 3, 1),
        lastDay: DateTime(2026, 3, 1),
        places: const [],
      ),
    ];
    test('12 月 15 日から翌年 1 月まで、その年のおでかけがあれば出す', () {
      expect(yearInReviewToShow(list, DateTime(2026, 12, 14)), isNull);
      expect(yearInReviewToShow(list, DateTime(2026, 12, 15)), 2026);
      expect(yearInReviewToShow(list, DateTime(2027, 1, 31)), 2026);
      expect(yearInReviewToShow(list, DateTime(2027, 2, 1)), isNull);
      expect(yearInReviewToShow(list, DateTime(2027, 12, 20)), isNull);
    });
  });
}
