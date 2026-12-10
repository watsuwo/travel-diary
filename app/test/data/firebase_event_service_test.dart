// FirebaseEventService のユニットテスト。偽物の Firestore (fake_cloud_firestore) で、読む形と書く項目だけを確かめる。
// だれが読み書きできるかは、ルールのテスト (firebase/tests/firestore.rules.test.ts) で確かめる。
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/data/firebase_event_service.dart';

void main() {
  late FakeFirebaseFirestore db;
  late FirebaseEventService service;

  setUp(() async {
    db = FakeFirebaseFirestore();
    service = FirebaseEventService(db: db);
    await db.doc('eventFeeds/tokyo').set({
      'regionId': 'tokyo',
      'name': '東京都',
      'nameEn': 'Tokyo',
      'events': [
        {
          'id': 'e1',
          'title': '紙と光',
          'startsOn': '2024-04-01',
          'endsOn': '2024-05-26',
          'closedDates': ['2024-05-07'],
        },
        {'id': 'bad', 'title': '会期がない'},
      ],
    });
    await db.doc('pairs/pair').set({
      'members': ['alice'],
    });
  });

  test('受け取れる都道府県は、一覧のあるもの', () async {
    final regions = await service.regions();
    expect(regions.map((r) => (r.id, r.name, r.labelFor('en'))), [
      ('tokyo', '東京都', 'Tokyo'),
    ]);
  });

  test('一覧を読む。読めない 1 件は除く。一覧がなければ null', () async {
    final feed = await service.watch('tokyo').first;
    expect(feed!.name, '東京都');
    expect(feed.events.map((e) => e.id), ['e1']);
    expect(feed.events.single.closedDates, {DateTime(2024, 5, 7)});
    expect(await service.watch('osaka').first, isNull);
  });

  test('都道府県を選ぶとペアに書き、受け取らないにすると消す', () async {
    await service.setRegion(pairId: 'pair', regionId: 'tokyo');
    expect((await db.doc('pairs/pair').get()).data()!['eventRegion'], 'tokyo');
    await service.setRegion(pairId: 'pair', regionId: null);
    expect(
      (await db.doc('pairs/pair').get()).data()!.containsKey('eventRegion'),
      isFalse,
    );
  });
}
