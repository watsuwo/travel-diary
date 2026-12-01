import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/domain/models.dart';

void main() {
  test('AppData は JSON にして戻すと同じ中身になる', () {
    final data = AppData(
      uid: 'a',
      pair: Pair(
        id: 'p',
        members: const ['a', 'b'],
        names: const {'a': 'さき', 'b': 'けんた'},
        startedOn: DateTime(2024, 4, 1),
        inviteCode: 'ABC123',
      ),
      places: [
        Place(
          id: 'pl',
          name: 'カフェ',
          tag: PlaceTag.food,
          addedBy: 'a',
          createdAt: DateTime(2024, 5, 1, 12, 30),
          url: 'https://example.com',
          memo: '朝が空いてる',
          hearts: const {'b', 'a'},
        ),
      ],
      plans: [
        Plan(
          id: 'pn',
          title: 'カフェ',
          date: DateTime(2024, 5, 4),
          createdBy: 'a',
          placeIds: ['pl'],
        ),
      ],
      memories: [
        Memory(
          id: 'm',
          title: 'カフェ',
          date: DateTime(2024, 5, 4),
          createdBy: 'b',
          planId: 'pn',
          photos: const ['photos/m/1.jpg'],
        ),
      ],
    );
    final back = AppData.fromJson(data.toJson());
    expect(back.toJson(), data.toJson());
    expect(back.pair!.startedOn, DateTime(2024, 4, 1));
    expect(back.places.single.hearts, {'a', 'b'});
  });

  test('項目が欠けた古い形の JSON も既定値で読める', () {
    final back = AppData.fromJson({
      'uid': 'a',
      'places': [
        {'id': 'pl', 'name': 'カフェ', 'createdAt': '2024-05-01T00:00:00.000'},
      ],
    });
    final p = back.places.single;
    expect(p.tag, PlaceTag.outing);
    expect(p.hearts, isEmpty);
    expect(back.pair, isNull);
    expect(back.plans, isEmpty);
  });

  test('ペアの解除は JSON にして戻しても残る', () {
    final pair = Pair(
      id: 'p',
      members: const ['a', 'b'],
      names: const {'a': 'さき'},
      startedOn: DateTime(2024, 4, 1),
      inviteCode: 'ABC123',
    ).unpair(by: 'b', at: DateTime(2024, 5, 1, 10, 30));
    final back = Pair.fromJson(pair.toJson());
    expect(back.isUnpaired, isTrue);
    expect(back.unpairedAt, DateTime(2024, 5, 1, 10, 30));
    expect(back.unpairedBy, 'b');
    expect(back.toJson(), pair.toJson());
  });

  test('解除の項目がない前の版のペアは、解除していないとして読める', () {
    final back = AppData.fromJson({
      'version': 1,
      'uid': 'a',
      'pair': {
        'id': 'p',
        'members': ['a', 'b'],
        'names': {'a': 'さき', 'b': 'けんた'},
        'startedOn': '2024-04-01',
        'inviteCode': 'ABC123',
      },
    });
    final pair = back.pair!;
    expect(pair.isUnpaired, isFalse);
    expect(pair.unpairedAt, isNull);
    expect(pair.unpairedBy, isNull);
    expect(pair.members, ['a', 'b']);
    // 名前を変えても解除の状態は変わらない
    expect(pair.copyWith(startedOn: DateTime(2024, 4, 2)).isUnpaired, isFalse);
  });

  test('思い出の行った場所は placeIds で読み書きする。前の形 (placeId 1 つ) も読める', () {
    final legacy = Memory.fromJson({
      'id': 'm',
      'title': '花火',
      'date': '2024-04-20',
      'placeId': 'old',
    });
    expect(legacy.placeIds, ['old']);
    final now = Memory.fromJson({
      'id': 'm',
      'title': '花火',
      'date': '2024-04-20',
      'placeIds': ['a', 'b'],
      'placeId': 'old',
    });
    expect(now.placeIds, ['a', 'b']);
    expect(Memory.fromJson(now.toJson()).placeIds, ['a', 'b']);
    expect(now.toJson().containsKey('placeId'), isFalse);
    expect(
      Memory.fromJson({'id': 'm', 'title': 't', 'date': '2024-04-20'}).placeIds,
      isEmpty,
    );
  });

  test('予定の場所は placeIds で読み書きし、古い版のために placeId に最初の場所も書く', () {
    final plan = Plan(
      id: 'p',
      title: '鎌倉',
      date: DateTime(2024, 5, 4),
      createdBy: 'a',
      placeIds: ['x', 'y'],
    );
    final j = plan.toJson();
    expect(j['placeIds'], ['x', 'y']);
    expect(j['placeId'], 'x');
    expect(Plan.fromJson(j).placeIds, ['x', 'y']);
    // 前の形 (placeId だけ)
    expect(planPlaceIdsFromJson(null, 'x'), ['x']);
    expect(planPlaceIdsFromJson(null, null), isEmpty);
    // 古い版のアプリが placeId だけを書き直した・外した
    expect(planPlaceIdsFromJson(['x', 'y'], 'z'), ['z']);
    expect(planPlaceIdsFromJson(['x', 'y'], null), isEmpty);
  });

  test('付き合った日がないペアは、startedOn を書かず、読むと null になる', () {
    const pair = Pair(
      id: 'p',
      members: ['a'],
      names: {'a': 'さき'},
      inviteCode: 'ABC234',
    );
    expect(pair.toJson().containsKey('startedOn'), isFalse);
    final back = Pair.fromJson(pair.toJson());
    expect(back.startedOn, isNull);
    expect(
      back.copyWith(startedOn: DateTime(2024, 4, 2)).startedOn,
      DateTime(2024, 4, 2),
    );
  });

  test('行きたい場所の位置は lat・lng で保存し、ない・おかしい値は null として読む', () {
    final p = Place(
      id: 'p',
      name: '喫茶 ふたり',
      tag: PlaceTag.food,
      addedBy: 'me',
      createdAt: DateTime(2024, 4, 1),
      location: const PlaceLocation(35.66, 139.7),
    );
    final json = p.toJson();
    expect(json['lat'], 35.66);
    expect(json['lng'], 139.7);
    expect(Place.fromJson(json).location, const PlaceLocation(35.66, 139.7));

    // 位置のない場所も lat・lng を null で書く (書き換えで消せるように)
    final none = p.copyWith(clearLocation: true).toJson();
    expect(none.containsKey('lat'), isTrue);
    expect(none['lat'], isNull);
    expect(Place.fromJson(none).location, isNull);

    // 前の版のデータ (lat・lng がない)
    expect(
      Place.fromJson(
        {...json}
          ..remove('lat')
          ..remove('lng'),
      ).location,
      isNull,
    );
    // 整数でも読み、範囲の外は読まない
    expect(
      Place.fromJson({...json, 'lat': 35, 'lng': 139}).location,
      const PlaceLocation(35, 139),
    );
    expect(Place.fromJson({...json, 'lat': 95.0}).location, isNull);
    expect(Place.fromJson({...json, 'lat': '35.6'}).location, isNull);
  });

  test('copyWith は位置を変えなければ残す', () {
    final p = Place(
      id: 'p',
      name: 'a',
      tag: PlaceTag.food,
      addedBy: 'me',
      createdAt: DateTime(2024, 4, 1),
      location: const PlaceLocation(1, 2),
    );
    expect(p.copyWith(name: 'b').location, const PlaceLocation(1, 2));
    expect(
      p.copyWith(location: const PlaceLocation(3, 4)).location,
      const PlaceLocation(3, 4),
    );
  });

  test('ふたりの「予定あり」の日を保存し、読み戻せる。前の版のデータ (busy がない) も読める', () {
    final data = AppData(
      uid: 'me',
      busy: {
        'me': {DateTime(2024, 5, 5), DateTime(2024, 5, 4)},
        'you': {DateTime(2024, 5, 11)},
      },
    );
    final json = data.toJson();
    expect(json['busy'], {
      'me': ['2024-05-04', '2024-05-05'],
      'you': ['2024-05-11'],
    });
    final back = AppData.fromJson(json);
    expect(back.busy, data.busy);
    expect(back.busyDays, {
      DateTime(2024, 5, 4),
      DateTime(2024, 5, 5),
      DateTime(2024, 5, 11),
    });
    expect(AppData.fromJson({...json}..remove('busy')).busy, isEmpty);
  });

  test('招待コードは発行から 24 時間で期限が切れる。発行した時刻のない古いペアは切れているとみなす', () {
    final issued = DateTime(2026, 11, 1, 15);
    final pair = Pair(
      id: 'p',
      members: const ['me'],
      names: const {'me': 'さき'},
      startedOn: DateTime(2024, 4, 1),
      inviteCode: 'ABC234',
      inviteIssuedAt: issued,
    );
    expect(pair.inviteExpiresAt, DateTime(2026, 11, 2, 15));
    expect(pair.inviteExpired(DateTime(2026, 11, 2, 14, 59)), isFalse);
    expect(pair.inviteExpired(DateTime(2026, 11, 2, 15)), isTrue);
    // JSON にして戻しても残る
    expect(Pair.fromJson(pair.toJson()).inviteIssuedAt, issued);
    final old = Pair.fromJson({
      'id': 'p',
      'members': ['me'],
      'startedOn': '2024-04-01',
      'inviteCode': 'ABC234',
    });
    expect(old.inviteIssuedAt, isNull);
    expect(old.inviteExpired(DateTime(2026, 11, 1)), isTrue);
  });
}
