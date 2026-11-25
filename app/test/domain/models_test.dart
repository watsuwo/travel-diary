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
}
