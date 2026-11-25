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
          placeId: 'pl',
        ),
      ],
      memories: [
        Memory(
          id: 'm',
          title: 'カフェ',
          date: DateTime(2024, 5, 4),
          createdBy: 'b',
          planId: 'pn',
          note: 'おいしかった',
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
}
