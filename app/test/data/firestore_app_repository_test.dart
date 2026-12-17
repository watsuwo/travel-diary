// FirestoreAppRepository のユニットテスト。偽物の Firestore (fake_cloud_firestore) で、端末なしで速く確かめる。
//
// ここで見るのは、Firebase がなくても決まることだけ: 書く項目・作った時刻と直した時刻の扱い・招待コードの形の判定・
// サーバーのエラーの置き換え。読み書きが相手に届くか、セキュリティルール・Cloud Functions の joinPair・
// サーバーの時刻とかみ合うかは、結合テスト (integration_test/firebase_emulator_test.dart) で
// Firebase Local Emulator Suite につないで確かめる (偽物では hasPendingWrites などが本物と違うため)。
// テストの分け方は docs/testing.md。
import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/data/app_repository.dart';
import 'package:odekake_techo/data/auth_service.dart';
import 'package:odekake_techo/data/firestore_app_repository.dart';
import 'package:odekake_techo/domain/models.dart';

class _FakeAuth implements AuthService {
  _FakeAuth(this.uid);
  final String uid;
  @override
  Future<String> signIn() async => uid;
}

void main() {
  late FakeFirebaseFirestore db;
  final subs = <StreamSubscription<AppData>>[];

  setUp(() => db = FakeFirebaseFirestore());
  tearDown(() async {
    for (final s in subs) {
      await s.cancel();
    }
    subs.clear();
  });

  FirestoreAppRepository repo(String uid, {required JoinPairCall join}) =>
      FirestoreAppRepository(db: db, auth: _FakeAuth(uid), joinPairCall: join);

  Future<void> noJoin({required String code, required String name}) async =>
      fail('joinPair は呼ばない');

  /// watch() の最新の値を持ち続ける。
  Future<AppData Function()> follow(AppRepository r) async {
    AppData? latest;
    final first = Completer<void>();
    subs.add(
      r.watch().listen((d) {
        latest = d;
        if (!first.isCompleted) first.complete();
      }),
    );
    await first.future;
    return () => latest!;
  }

  test('書いた直後でサーバーの時刻がまだ決まっていない (null) 文書は、端末の時刻 (いま) で読む', () async {
    await db.doc('users/alice').set({'pairId': 'pair'});
    await db.doc('pairs/pair').set({
      'members': ['alice'],
      'inviteCode': 'ABC234',
    });
    await db.doc('pairs/pair/places/p1').set({
      'name': 'カフェ',
      'tag': 'food',
      'addedBy': 'alice',
      'createdAt': null,
      'updatedAt': null,
    });
    final before = DateTime.now();
    final now = await follow(repo('alice', join: noJoin));
    final place = now().places.single;
    expect(place.createdAt.isBefore(before), isFalse);
    expect(place.updatedAt.isBefore(before), isFalse);
  });

  test('一覧が変わったときは、変わった文書だけを読み直す (ほかの文書のモデルは前のものを使い回す)', () async {
    await db.doc('users/alice').set({'pairId': 'pair'});
    await db.doc('pairs/pair').set({
      'members': ['alice'],
      'inviteCode': 'ABC234',
    });
    final stamp = Timestamp.fromDate(DateTime(2024));
    Map<String, Object?> memory(String title, String date) => {
      'title': title,
      'date': date,
      'createdAt': stamp,
      'updatedAt': stamp,
    };
    await db.doc('pairs/pair/memories/a').set(memory('海', '2024-05-01'));
    await db.doc('pairs/pair/memories/b').set(memory('山', '2024-05-02'));
    final now = await follow(repo('alice', join: noJoin));
    final before = now().memories;
    expect(before.map((m) => m.id), ['a', 'b']);

    await db.doc('pairs/pair/memories/b').update({'title': '高い山'});
    await pumpEventQueue();
    final after = now().memories;
    expect(after.map((m) => m.title), ['海', '高い山']);
    expect(identical(after[0], before[0]), isTrue);

    await db.doc('pairs/pair/memories/a').delete();
    await pumpEventQueue();
    expect(now().memories.map((m) => m.id), ['b']);
  });

  test('読めない文書 (アプリを通さずに書かれた形) は飛ばし、ほかの文書は読む', () async {
    await db.doc('users/alice').set({'pairId': 'pair'});
    await db.doc('pairs/pair').set({
      'members': ['alice'],
      'inviteCode': 'ABC234',
    });
    final stamp = Timestamp.fromDate(DateTime(2024));
    await db.doc('pairs/pair/memories/ok').set({
      'title': '海',
      'date': '2024-05-04',
      'createdAt': stamp,
      'updatedAt': stamp,
    });
    await db.doc('pairs/pair/memories/bad').set({
      'title': 42,
      'date': '2024-05-04',
      'createdAt': stamp,
      'updatedAt': stamp,
    });
    final now = await follow(repo('alice', join: noJoin));
    expect(now().memories.map((m) => m.id), ['ok']);
  });

  test('個人の予定は持ち主 (owner) を書き、ふたりの予定に戻したら項目ごと消す', () async {
    await db.doc('users/alice').set({'pairId': 'pair'});
    await db.doc('pairs/pair').set({
      'members': ['alice', 'bob'],
      'startedOn': '2023-01-01',
    });
    final r = repo('alice', join: noJoin);
    final now = await follow(r);
    final plan = Plan(
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      id: 'mine',
      title: '歯医者',
      date: DateTime(2024, 5, 4),
      createdBy: 'alice',
      owner: 'alice',
    );
    await r.addPlan(plan);
    expect(
      (await db.doc('pairs/pair/plans/mine').get()).data()!['owner'],
      'alice',
    );
    await r.updatePlan(
      Plan(
        createdAt: plan.createdAt,
        updatedAt: plan.updatedAt,
        id: plan.id,
        title: plan.title,
        date: plan.date,
        createdBy: 'alice',
      ),
    );
    final after = (await db.doc('pairs/pair/plans/mine').get()).data()!;
    expect(after.containsKey('owner'), isFalse);
    await pumpEventQueue();
    expect(now().plans.single.personal, isFalse);
  });

  test('予定・思い出の編集は、アプリが書ける項目だけを書く (作った人はそのまま。写真は足し外ししなければ触らない)', () async {
    await db.doc('users/alice').set({'pairId': 'pair'});
    await db.doc('pairs/pair').set({
      'members': ['alice', 'bob'],
      'startedOn': '2023-01-01',
    });
    final created = Timestamp.fromDate(DateTime(2024, 4, 1));
    await db.doc('pairs/pair/plans/p1').set({
      'title': '美術館',
      'date': '2024-05-04',
      'endDate': '2024-05-04',
      'createdBy': 'bob',
      'createdAt': created,
      'updatedAt': created,
    });
    await db.doc('pairs/pair/memories/m1').set({
      'title': '花火',
      'date': '2024-04-20',
      'createdBy': 'bob',
      'createdAt': created,
      'updatedAt': created,
      'photos': ['pairs/pair/memories/m1/1.jpg'],
    });
    final r = repo('alice', join: noJoin);
    final now = await follow(r);
    final plan = now().plans.single;
    await r.updatePlan(
      Plan(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: plan.id,
        title: '美術館めぐり',
        date: DateTime(2024, 5, 5),
        endDate: DateTime(2024, 5, 7),
        createdBy: 'alice',
        placeIds: ['p9'],
      ),
    );
    final memory = now().memories.single;
    await r.updateMemory(
      Memory(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: memory.id,
        title: '花火大会',
        date: DateTime(2024, 4, 21),
        createdBy: 'alice',
        placeIds: ['p9'],
        photos: memory.photos,
      ),
    );

    final p = (await db.doc('pairs/pair/plans/p1').get()).data()!;
    expect(p['title'], '美術館めぐり');
    expect(p['date'], '2024-05-05');
    expect(p['endDate'], '2024-05-07');
    expect(p['placeIds'], ['p9']);
    expect(p.containsKey('placeId'), isFalse);
    expect(p['createdBy'], 'bob');
    // ふたりの予定のまま (持ち主の項目は書かない)
    expect(p.containsKey('owner'), isFalse);
    // 作った時刻はそのまま、直した時刻だけサーバーの時刻に変わる
    expect(p['createdAt'], created);
    expect(p['updatedAt'], isNot(created));
    final m = (await db.doc('pairs/pair/memories/m1').get()).data()!;
    expect(m['title'], '花火大会');
    expect(m['date'], '2024-04-21');
    expect(m['placeIds'], ['p9']);
    expect(m['createdBy'], 'bob');
    expect(m['createdAt'], created);
    expect(m['updatedAt'], isNot(created));
    expect(m['photos'], ['pairs/pair/memories/m1/1.jpg']);
  });

  // 行きたい場所・予定・思い出・記念日・予定ありの日の、作る・読む・直す・消す。
  // 偽物の Firestore なので、ルールに通るか・相手に届くかは結合テストと firebase/tests で見る。
  group('作る・読む・直す・消す', () {
    late FirestoreAppRepository r;
    late AppData Function() now;

    setUp(() async {
      await db.doc('users/alice').set({'pairId': 'pair'});
      await db.doc('pairs/pair').set({
        'members': ['alice', 'bob'],
        'startedOn': '2023-01-01',
      });
      r = repo('alice', join: noJoin);
      now = await follow(r);
      // 8 つの購読がそろうまで待つ
      await pumpEventQueue();
    });

    Future<Map<String, dynamic>?> raw(String path) async =>
        (await db.doc(path).get()).data();

    test('イベントから入れた行きたい場所は、イベントの ID と会期の終わりを書いて読む。ほかの場所には書かない', () async {
      final now0 = DateTime(2024, 5, 1);
      await r.addPlace(
        Place(
          id: 'ev',
          name: '紙と光',
          addedBy: 'alice',
          createdAt: now0,
          updatedAt: now0,
          eventId: 'e1',
          endsOn: DateTime(2024, 5, 26),
        ),
      );
      await r.addPlace(
        Place(
          id: 'cafe',
          name: 'カフェ',
          addedBy: 'alice',
          createdAt: now0,
          updatedAt: now0,
        ),
      );
      await pumpEventQueue();
      final ev = (await raw('pairs/pair/places/ev'))!;
      expect(ev['eventId'], 'e1');
      expect(ev['endsOn'], '2024-05-26');
      final cafe = (await raw('pairs/pair/places/cafe'))!;
      expect(cafe.containsKey('eventId'), isFalse);
      expect(cafe.containsKey('endsOn'), isFalse);
      final read = now().placeById('ev')!;
      expect(read.eventId, 'e1');
      expect(read.endsOn, DateTime(2024, 5, 26));
      // 直しても、イベントの項目は残る
      await r.updatePlace(read.copyWith(name: '紙と光 (企画展)'));
      await pumpEventQueue();
      expect((await raw('pairs/pair/places/ev'))!['eventId'], 'e1');
    });

    test('ペアの受け取る都道府県 (eventRegion) を読む', () async {
      expect(now().pair!.eventRegion, isNull);
      await db.doc('pairs/pair').update({'eventRegion': 'tokyo'});
      await pumpEventQueue();
      expect(now().pair!.eventRegion, 'tokyo');
    });

    test('行きたい場所: 作って (作った時刻と直した時刻はサーバーの時刻)、中身を直し (位置は消せる)、消せる', () async {
      final place = Place(
        updatedAt: DateTime(2024, 5, 1),
        id: 'p1',
        name: 'カフェ',
        tag: PlaceTag.food,
        addedBy: 'alice',
        createdAt: DateTime(2024, 5, 1),
        url: 'https://example.com',
        address: '東京',
        location: const PlaceLocation(35.1, 139.2),
      );
      await r.addPlace(place);
      await pumpEventQueue();
      expect(now().places.single.name, 'カフェ');
      expect(now().places.single.location?.lat, 35.1);
      // 作った時刻・直した時刻は、端末の時刻ではなくサーバーの時刻 (Timestamp) で書く
      var raw1 = (await raw('pairs/pair/places/p1'))!;
      expect(raw1['createdAt'], isA<Timestamp>());
      expect(raw1['updatedAt'], isA<Timestamp>());
      expect(raw1.containsKey('memo'), isFalse);
      expect(raw1.containsKey('hearts'), isFalse);
      final createdAt = raw1['createdAt'];

      // 地域がなければ null を書く
      expect(raw1.containsKey('area'), isTrue);
      expect(raw1['area'], isNull);

      await r.updatePlace(
        place.copyWith(
          area: const PlaceArea(prefecture: '神奈川県', city: '鎌倉市'),
        ),
      );
      await pumpEventQueue();
      expect((await raw('pairs/pair/places/p1'))!['area'], {
        'prefecture': '神奈川県',
        'city': '鎌倉市',
      });
      expect(
        now().places.single.area,
        const PlaceArea(prefecture: '神奈川県', city: '鎌倉市'),
      );

      await r.updatePlace(place.copyWith(name: '海辺のカフェ', clearLocation: true));
      await pumpEventQueue();
      final p = now().places.single;
      expect(p.name, '海辺のカフェ');
      expect(p.location, isNull);
      expect(p.area, isNull);
      expect(p.addedBy, 'alice');
      // 作った時刻は変わらない
      raw1 = (await raw('pairs/pair/places/p1'))!;
      expect(raw1['createdAt'], createdAt);

      await r.deletePlace('p1');
      await pumpEventQueue();
      expect(now().places, isEmpty);
      expect(await raw('pairs/pair/places/p1'), isNull);
    });

    test('予定: 作って、直し (行きたい場所は外せる)、消せる', () async {
      final plan = Plan(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'pl1',
        title: '鎌倉',
        date: DateTime(2024, 5, 4),
        createdBy: 'alice',
        placeIds: ['p1'],
        address: '鎌倉',
      );
      await r.addPlan(plan);
      await pumpEventQueue();
      expect(now().plans.single.title, '鎌倉');
      expect(now().plans.single.placeIds, ['p1']);
      expect(
        (await raw('pairs/pair/plans/pl1'))!['createdAt'],
        isA<Timestamp>(),
      );

      await r.updatePlan(
        Plan(
          createdAt: DateTime(2024),
          updatedAt: DateTime(2024),
          id: 'pl1',
          title: '江ノ島',
          date: DateTime(2024, 5, 5),
          createdBy: 'alice',
        ),
      );
      await pumpEventQueue();
      final p = now().plans.single;
      expect(p.title, '江ノ島');
      expect(p.date, DateTime(2024, 5, 5));
      expect(p.placeIds, isEmpty);

      await r.deletePlan('pl1');
      await pumpEventQueue();
      expect(now().plans, isEmpty);
    });

    test('思い出: 作って、直し (行った場所は外せる)、消せる', () async {
      await r.addMemory(
        Memory(
          createdAt: DateTime(2024),
          updatedAt: DateTime(2024),
          id: 'm1',
          title: '花火',
          date: DateTime(2024, 4, 20),
          createdBy: 'alice',
          planId: 'pl1',
          placeIds: ['p1'],
          photos: const ['pairs/pair/memories/m1/1.jpg'],
        ),
      );
      await pumpEventQueue();
      expect(now().memories.single.title, '花火');

      await r.updateMemory(
        Memory(
          createdAt: DateTime(2024),
          updatedAt: DateTime(2024),
          id: 'm1',
          title: '花火大会',
          date: DateTime(2024, 4, 21),
          createdBy: 'alice',
          // 1 枚外して、1 枚足した
          photos: const ['pairs/pair/memories/m1/2.jpg'],
        ),
        addedPhotos: const ['pairs/pair/memories/m1/2.jpg'],
        removedPhotos: const ['pairs/pair/memories/m1/1.jpg'],
      );
      await pumpEventQueue();
      final m = now().memories.single;
      expect(m.title, '花火大会');
      expect(m.date, DateTime(2024, 4, 21));
      expect(m.placeIds, isEmpty);
      // 予定とのつながり・作った人は、編集では変わらない
      expect(m.photos, ['pairs/pair/memories/m1/2.jpg']);
      expect(m.planId, 'pl1');
      expect(m.createdBy, 'alice');

      await r.deleteMemory('m1');
      await pumpEventQueue();
      expect(now().memories, isEmpty);
    });

    test('思い出の写真は足した・外したものだけを書くので、相手が同時に足した写真を消さない', () async {
      const mine = 'pairs/pair/memories/m1/mine.jpg';
      const theirs = 'pairs/pair/memories/m1/theirs.jpg';
      const old = 'pairs/pair/memories/m1/old.jpg';
      final memory = Memory(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'm1',
        title: '花火',
        date: DateTime(2024, 4, 20),
        createdBy: 'alice',
        photos: const [old],
      );
      await r.addMemory(memory);
      await pumpEventQueue();
      // 相手が、こちらが知らないうちに 1 枚足した
      await db.doc('pairs/pair/memories/m1').update({
        'photos': [old, theirs],
      });
      // こちらは古い一覧 ([old]) を見て、old を外して mine を足す
      await r.updateMemory(
        Memory(
          createdAt: memory.createdAt,
          updatedAt: memory.updatedAt,
          id: 'm1',
          title: '花火',
          date: memory.date,
          createdBy: 'alice',
          photos: const [mine],
        ),
        addedPhotos: const [mine],
        removedPhotos: const [old],
      );
      await pumpEventQueue();
      final photos = (await db.doc('pairs/pair/memories/m1').get()).get(
        'photos',
      );
      expect(photos, [theirs, mine]);
    });

    test('記念日: 作って、同じ id で直し、消せる', () async {
      SpecialDay day(String title) => SpecialDay(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'sd1',
        kind: SpecialDayKind.other,
        title: title,
        date: DateTime(2023, 12, 24),
        createdBy: 'alice',
      );
      await r.addSpecialDay(day('初めて会った日'));
      await pumpEventQueue();
      expect(now().specialDays.single.title, '初めて会った日');
      final createdAt = (await raw('pairs/pair/specialDays/sd1'))!['createdAt'];
      expect(createdAt, isA<Timestamp>());
      await r.updateSpecialDay(day('はじめての旅行'));
      await pumpEventQueue();
      expect(now().specialDays.single.title, 'はじめての旅行');
      expect(
        (await raw('pairs/pair/specialDays/sd1'))!['createdAt'],
        createdAt,
      );
      await r.deleteSpecialDay('sd1');
      await pumpEventQueue();
      expect(now().specialDays, isEmpty);
    });

    test('ペア: 呼び名と付き合った日は、その項目だけを直す', () async {
      await db.doc('pairs/pair').update({
        'names': {'alice': 'さき', 'bob': 'けんた'},
      });
      await r.updatePair(myName: 'さきちゃん');
      await r.updatePair(startedOn: DateTime(2022, 12, 25));
      await pumpEventQueue();
      final pair = now().pair!;
      expect(pair.names['alice'], 'さきちゃん');
      expect(pair.names['bob'], 'けんた');
      expect(pair.startedOn, DateTime(2022, 12, 25));
    });
  });

  group('招待コードで参加', () {
    test('コードは区切りの「-」と空白を除き、大文字の 10 文字にしてサーバーに送る', () async {
      String? sent;
      final r = repo(
        'bob',
        join: ({required code, required name}) async {
          sent = code;
        },
      );
      await follow(r);
      await r.joinPair(code: ' abcde-23456 ', myName: 'けんた');
      expect(sent, 'ABCDE23456');
    });

    test('形の違うコードはサーバーに送らずに「見つからない」にする', () async {
      var called = false;
      final r = repo(
        'bob',
        join: ({required code, required name}) async => called = true,
      );
      await follow(r);
      await expectLater(
        r.joinPair(code: 'ABC10', myName: 'けんた'),
        throwsA(
          isA<PairJoinException>().having(
            (e) => e.error,
            'error',
            PairJoinError.notFound,
          ),
        ),
      );
      expect(called, isFalse);
    });

    test('サーバーのエラーを理由に置き換える', () async {
      for (final (errorCode, error) in [
        ('not-found', PairJoinError.notFound),
        ('invalid-argument', PairJoinError.notFound),
        ('failed-precondition', PairJoinError.pairFull),
        ('already-exists', PairJoinError.alreadyPaired),
        ('unavailable', PairJoinError.unavailable),
        ('internal', PairJoinError.unavailable),
      ]) {
        final r = repo(
          'bob',
          join: ({required code, required name}) async =>
              throw FirebaseFunctionsException(message: 'x', code: errorCode),
        );
        await expectLater(
          r.joinPair(code: 'ABCDE-23456', myName: 'けんた'),
          throwsA(
            isA<PairJoinException>().having((e) => e.error, errorCode, error),
          ),
        );
      }
    });
  });
}
