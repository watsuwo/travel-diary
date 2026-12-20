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
          updatedAt: DateTime(2024, 5, 2, 8),
          id: 'pl',
          name: 'カフェ',
          tag: PlaceTag.food,
          addedBy: 'a',
          createdAt: DateTime(2024, 5, 1, 12, 30),
          url: 'https://example.com',
        ),
      ],
      plans: [
        Plan(
          createdAt: DateTime(2024, 5, 1, 9),
          updatedAt: DateTime(2024, 5, 3, 9),
          id: 'pn',
          title: 'カフェ',
          date: DateTime(2024, 5, 4),
          createdBy: 'a',
          placeIds: ['pl'],
        ),
      ],
      specialDays: [
        SpecialDay(
          createdAt: DateTime(2024, 5, 1, 10),
          updatedAt: DateTime(2024, 5, 3, 10),
          id: 'sd',
          kind: SpecialDayKind.other,
          title: '初めて会った日',
          date: DateTime(2023, 12, 24),
          createdBy: 'a',
        ),
      ],
      memories: [
        Memory(
          createdAt: DateTime(2024, 5, 4, 20),
          updatedAt: DateTime(2024, 5, 5, 20),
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
    // 行きたい場所・予定・思い出・記念日は、作った時刻と直した時刻を持つ
    expect(back.places.single.createdAt, DateTime(2024, 5, 1, 12, 30));
    expect(back.places.single.updatedAt, DateTime(2024, 5, 2, 8));
    expect(back.plans.single.createdAt, DateTime(2024, 5, 1, 9));
    expect(back.plans.single.updatedAt, DateTime(2024, 5, 3, 9));
    expect(back.memories.single.createdAt, DateTime(2024, 5, 4, 20));
    expect(back.memories.single.updatedAt, DateTime(2024, 5, 5, 20));
    expect(back.specialDays.single.createdAt, DateTime(2024, 5, 1, 10));
    expect(back.specialDays.single.updatedAt, DateTime(2024, 5, 3, 10));
    // 保存データには前の形・使っていない項目を書かない
    final place = data.places.single.toJson();
    expect(place.containsKey('memo'), isFalse);
    expect(place.containsKey('hearts'), isFalse);
    final plan = data.plans.single.toJson();
    expect(plan.containsKey('placeId'), isFalse);
    expect(plan.containsKey('memo'), isFalse);
  });

  test('作った時刻・直した時刻は、文字列 (端末の中の JSON) でも DateTime (Firestore から) でも読める', () {
    final place = Place(
      id: 'pl',
      name: 'カフェ',
      tag: PlaceTag.food,
      addedBy: 'a',
      createdAt: DateTime(2024, 5, 1, 12, 30),
      updatedAt: DateTime(2024, 5, 2, 8),
    );
    final json = place.toJson();
    expect(json['createdAt'], '2024-05-01T12:30:00.000');
    expect(Place.fromJson(json).updatedAt, DateTime(2024, 5, 2, 8));
    final fromServer = Place.fromJson({
      ...json,
      'createdAt': DateTime(2024, 5, 1, 12, 30),
      'updatedAt': DateTime(2024, 5, 2, 8),
    });
    expect(fromServer.createdAt, DateTime(2024, 5, 1, 12, 30));
    expect(fromServer.updatedAt, DateTime(2024, 5, 2, 8));
    // copyWith は作った時刻を変えず、直した時刻だけ変えられる
    final next = place.copyWith(updatedAt: DateTime(2024, 6, 1));
    expect(next.createdAt, place.createdAt);
    expect(next.updatedAt, DateTime(2024, 6, 1));
  });

  test('地域: 保存して読める。位置を消すのとは別に、地域だけ消せる。都道府県がなければ読まない', () {
    final place = Place(
      id: 'pl',
      name: 'カフェ',
      tag: PlaceTag.food,
      addedBy: 'a',
      createdAt: DateTime(2024, 5, 1),
      updatedAt: DateTime(2024, 5, 1),
      location: const PlaceLocation(35.3, 139.5),
      area: const PlaceArea(prefecture: '神奈川県', city: '鎌倉市'),
    );
    expect(place.toJson()['area'], {'prefecture': '神奈川県', 'city': '鎌倉市'});
    expect(Place.fromJson(place.toJson()).area, place.area);
    expect(place.area!.label, '神奈川県 鎌倉市');
    expect(const PlaceArea(prefecture: '東京都').label, '東京都');
    // 地域がないときも null を書く (書き換えで消せるように)
    final cleared = place.copyWith(clearArea: true);
    expect(cleared.area, isNull);
    expect(cleared.toJson().containsKey('area'), isTrue);
    expect(cleared.toJson()['area'], isNull);
    expect(Place.fromJson(cleared.toJson()).area, isNull);
    // 市区町村がなくても、都道府県があれば読める。都道府県がなければ読まない
    expect(
      PlaceArea.tryParse({'prefecture': '東京都'}),
      const PlaceArea(prefecture: '東京都'),
    );
    expect(PlaceArea.tryParse({'city': '鎌倉市'}), isNull);
    expect(PlaceArea.tryParse({'prefecture': '', 'city': '鎌倉市'}), isNull);
    expect(PlaceArea.tryParse('神奈川県'), isNull);
    expect(PlaceArea.tryParse(null), isNull);
  });

  test('タグは 6 つ。名前で書き、知らない名前は other として読む', () {
    expect(PlaceTag.values.map((t) => t.name), [
      'food',
      'shop',
      'sightseeing',
      'nature',
      'trip',
    ]);
    expect(PlaceTag.fromName('nature'), PlaceTag.nature);
    // ない・前のタグ (other など)・知らない名前は、タグなし
    expect(PlaceTag.fromName(null), isNull);
    expect(PlaceTag.fromName('other'), isNull);
    expect(PlaceTag.fromName('secret'), isNull);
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

  test('解除の項目がないペアは、解除していないとして読める', () {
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

  test('思い出の行った場所と、予定の場所は placeIds で読み書きする', () {
    final plan = Plan(
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      id: 'p',
      title: '鎌倉',
      date: DateTime(2024, 5, 4),
      createdBy: 'a',
      placeIds: ['x', 'y'],
    );
    final j = plan.toJson();
    expect(j['placeIds'], ['x', 'y']);
    expect(Plan.fromJson(j).placeIds, ['x', 'y']);
    // 最初の場所は、住所・写真の候補の位置に使う。保存データには書かない
    expect(plan.firstPlaceId, 'x');
    expect(j.containsKey('placeId'), isFalse);

    final memory = Memory(
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      id: 'm',
      title: '花火',
      date: DateTime(2024, 4, 20),
      createdBy: 'a',
      placeIds: ['a', 'b'],
    );
    expect(Memory.fromJson(memory.toJson()).placeIds, ['a', 'b']);
    expect(memory.toJson().containsKey('placeId'), isFalse);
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
      updatedAt: DateTime(2024, 4, 1),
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

    // lat・lng がなければ位置なし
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
      updatedAt: DateTime(2024, 4, 1),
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

  test('前の版で保存した「予定あり」(busy) が残っていても読める', () {
    final back = AppData.fromJson({
      'uid': 'me',
      'busy': {
        'me': ['2024-05-04'],
      },
    });
    expect(back.uid, 'me');
    expect(back.toJson().containsKey('busy'), isFalse);
  });

  test('招待コードは発行から 24 時間で期限が切れる。発行した時刻が決まっていないペアは切れているとみなす', () {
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

  test('場所の ID・写真のパスに文字列でない値が入っていても、それだけを捨てて読む', () {
    final j = {
      'id': 'm1',
      'title': '海',
      'date': '2024-05-04',
      'createdAt': '2024-05-04T00:00:00.000',
      'updatedAt': '2024-05-04T00:00:00.000',
      'placeIds': ['a', 42, null],
      'photos': [
        {'bad': 'map'},
        'pairs/p/memories/m1/1.jpg',
      ],
    };
    final m = Memory.fromJson(j);
    expect(m.placeIds, ['a']);
    expect(m.photos, ['pairs/p/memories/m1/1.jpg']);
    expect(Memory.fromJson({...j, 'photos': 'not a list'}).photos, isEmpty);
    expect(
      Plan.fromJson({
        ...j,
        'endDate': '2024-05-04',
        'placeIds': [1, 'b'],
      }).placeIds,
      ['b'],
    );
  });

  test('個人の予定の持ち主 (owner) は JSON にして戻しても残る。ないもの・空のものはふたりの予定', () {
    final plan = Plan(
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      id: 'p',
      title: '歯医者',
      date: DateTime(2024, 5, 4),
      createdBy: 'me',
      owner: 'me',
    );
    final back = Plan.fromJson(plan.toJson());
    expect(back.owner, 'me');
    expect(back.personal, isTrue);
    expect(back.editableBy('me'), isTrue);
    expect(back.editableBy('you'), isFalse);
    expect(back.withSkipped(true).owner, 'me');
    final shared = Plan.fromJson({...plan.toJson()..remove('owner')});
    expect(shared.personal, isFalse);
    expect(shared.toJson().containsKey('owner'), isFalse);
    expect(shared.editableBy('you'), isTrue);
    expect(Plan.fromJson({...plan.toJson(), 'owner': ''}).personal, isFalse);
  });

  test('予定のメモは JSON にして戻しても残る。空なら書かない', () {
    final plan = Plan(
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      id: 'p',
      title: '水族館',
      date: DateTime(2024, 5, 4),
      createdBy: 'me',
      memo: '10時に駅\n水着',
    );
    expect(Plan.fromJson(plan.toJson()).memo, '10時に駅\n水着');
    expect(plan.withSkipped(true).memo, '10時に駅\n水着');
    final none = Plan.fromJson({...plan.toJson()..remove('memo')});
    expect(none.memo, '');
    expect(none.toJson().containsKey('memo'), isFalse);
  });
}
