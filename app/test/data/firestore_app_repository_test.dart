// FirestoreAppRepository のユニットテスト。偽物の Firestore (fake_cloud_firestore) で、端末なしで速く確かめる。
//
// ここで見るのは、Firebase がなくても決まることだけ: 前からある文書の読み方・招待コードの形の判定・
// サーバーのエラーの置き換え。読み書きが相手に届くか、セキュリティルール・Cloud Functions の joinPair・
// サーバーの時刻とかみ合うかは、結合テスト (integration_test/firebase_emulator_test.dart) で
// Firebase Local Emulator Suite につないで確かめる (偽物では hasPendingWrites などが本物と違うため)。
// テストの分け方は docs/testing.md。
import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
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

  test('前からある文書 (項目が欠けている) も読める', () async {
    await db.doc('users/alice').set({'pairId': 'old'});
    await db.doc('pairs/old').set({
      'members': ['alice'],
      'startedOn': '2023-01-01',
    });
    await db.doc('pairs/old/places/p1').set({
      'name': 'カフェ',
      'createdAt': '2023-02-01T10:00:00.000',
    });
    final now = await follow(repo('alice', join: noJoin));
    expect(now().pair!.inviteCode, '');
    expect(now().places.single.tag, PlaceTag.outing);
    expect(now().places.single.hearts, isEmpty);
  });

  test('予定・思い出の編集は、アプリが書ける項目だけを書く (週末の案の項目・作った人はそのまま。写真は渡した並びで書く)', () async {
    await db.doc('users/alice').set({'pairId': 'pair'});
    await db.doc('pairs/pair').set({
      'members': ['alice', 'bob'],
      'startedOn': '2023-01-01',
    });
    final stops = [
      {'startsAt': '13:00', 'name': '美術館'},
    ];
    await db.doc('pairs/pair/plans/p1').set({
      'title': '週末の案',
      'date': '2024-05-04',
      'createdBy': 'bob',
      'stops': stops,
      'suggestionId': '2024-05-04',
    });
    await db.doc('pairs/pair/memories/m1').set({
      'title': '花火',
      'date': '2024-04-20',
      'createdBy': 'bob',
      'photos': ['pairs/pair/memories/m1/1.jpg'],
    });
    final r = repo('alice', join: noJoin);
    final now = await follow(r);
    final plan = now().plans.single;
    await r.updatePlan(
      Plan(
        id: plan.id,
        title: '美術館めぐり',
        date: DateTime(2024, 5, 5),
        createdBy: 'alice',
        placeId: 'p9',
      ),
    );
    final memory = now().memories.single;
    await r.updateMemory(
      Memory(
        id: memory.id,
        title: '花火大会',
        date: DateTime(2024, 4, 21),
        createdBy: 'alice',
        placeIds: ['p9'],
        note: 'たのしかった',
        photos: memory.photos,
      ),
    );

    final p = (await db.doc('pairs/pair/plans/p1').get()).data()!;
    expect(p['title'], '美術館めぐり');
    expect(p['date'], '2024-05-05');
    expect(p['placeId'], 'p9');
    expect(p['createdBy'], 'bob');
    expect(p['stops'], stops);
    expect(p['suggestionId'], '2024-05-04');
    final m = (await db.doc('pairs/pair/memories/m1').get()).data()!;
    expect(m['title'], '花火大会');
    expect(m['date'], '2024-04-21');
    expect(m['note'], 'たのしかった');
    expect(m['placeIds'], ['p9']);
    expect(m['createdBy'], 'bob');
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

    test('行きたい場所: 作って、中身を直し (位置は消せる)、ハートは自分の分だけ、消せる', () async {
      final place = Place(
        id: 'p1',
        name: 'カフェ',
        tag: PlaceTag.food,
        addedBy: 'alice',
        createdAt: DateTime(2024, 5, 1),
        url: 'https://example.com',
        address: '東京',
        memo: 'テラス席',
        location: const PlaceLocation(35.1, 139.2),
      );
      await r.addPlace(place);
      await pumpEventQueue();
      expect(now().places.single.name, 'カフェ');
      expect(now().places.single.location?.lat, 35.1);

      // 相手が付けたハートは、書き換えで消えない
      await db.doc('pairs/pair/places/p1').update({
        'hearts': ['bob'],
      });
      await r.updatePlace(
        place.copyWith(name: '海辺のカフェ', memo: '', clearLocation: true),
      );
      await pumpEventQueue();
      var p = now().places.single;
      expect(p.name, '海辺のカフェ');
      expect(p.memo, '');
      expect(p.location, isNull);
      expect(p.hearts, {'bob'});
      expect(p.addedBy, 'alice');

      await r.setHeart('p1', on: true);
      await pumpEventQueue();
      expect(now().places.single.hearts, {'alice', 'bob'});
      await r.setHeart('p1', on: false);
      await pumpEventQueue();
      expect(now().places.single.hearts, {'bob'});

      await r.deletePlace('p1');
      await pumpEventQueue();
      expect(now().places, isEmpty);
      expect(await raw('pairs/pair/places/p1'), isNull);
    });

    test('予定: 作って、直し (行きたい場所は外せる)、消せる', () async {
      final plan = Plan(
        id: 'pl1',
        title: '鎌倉',
        date: DateTime(2024, 5, 4),
        createdBy: 'alice',
        placeId: 'p1',
        address: '鎌倉',
        memo: '朝から',
      );
      await r.addPlan(plan);
      await pumpEventQueue();
      expect(now().plans.single.title, '鎌倉');
      expect(now().plans.single.placeId, 'p1');

      await r.updatePlan(
        Plan(
          id: 'pl1',
          title: '江ノ島',
          date: DateTime(2024, 5, 5),
          createdBy: 'alice',
          memo: '',
        ),
      );
      await pumpEventQueue();
      final p = now().plans.single;
      expect(p.title, '江ノ島');
      expect(p.date, DateTime(2024, 5, 5));
      expect(p.placeId, isNull);
      expect(p.memo, '');

      await r.deletePlan('pl1');
      await pumpEventQueue();
      expect(now().plans, isEmpty);
    });

    test('思い出: 作って、直し (行った場所は外せる)、消せる', () async {
      await r.addMemory(
        Memory(
          id: 'm1',
          title: '花火',
          date: DateTime(2024, 4, 20),
          createdBy: 'alice',
          planId: 'pl1',
          placeIds: ['p1'],
          note: 'きれいだった',
          photos: const ['pairs/pair/memories/m1/1.jpg'],
        ),
      );
      await pumpEventQueue();
      expect(now().memories.single.note, 'きれいだった');

      await r.updateMemory(
        Memory(
          id: 'm1',
          title: '花火大会',
          date: DateTime(2024, 4, 21),
          createdBy: 'alice',
          note: '',
          // 1 枚外して、1 枚足した
          photos: const ['pairs/pair/memories/m1/2.jpg'],
        ),
      );
      await pumpEventQueue();
      final m = now().memories.single;
      expect(m.title, '花火大会');
      expect(m.date, DateTime(2024, 4, 21));
      expect(m.placeIds, isEmpty);
      expect(m.note, '');
      // 写真は渡した並びになる。予定とのつながり・作った人は、編集では変わらない
      expect(m.photos, ['pairs/pair/memories/m1/2.jpg']);
      expect(m.planId, 'pl1');
      expect(m.createdBy, 'alice');

      await r.deleteMemory('m1');
      await pumpEventQueue();
      expect(now().memories, isEmpty);
    });

    test('記念日: 作って、同じ id で直し、消せる', () async {
      SpecialDay day(String title) => SpecialDay(
        id: 'sd1',
        kind: SpecialDayKind.other,
        title: title,
        date: DateTime(2023, 12, 24),
        createdBy: 'alice',
      );
      await r.saveSpecialDay(day('初めて会った日'));
      await pumpEventQueue();
      expect(now().specialDays.single.title, '初めて会った日');
      await r.saveSpecialDay(day('はじめての旅行'));
      await pumpEventQueue();
      expect(now().specialDays.single.title, 'はじめての旅行');
      await r.deleteSpecialDay('sd1');
      await pumpEventQueue();
      expect(now().specialDays, isEmpty);
    });

    test('「予定あり」の日: 自分の分を書き、書き直し、null で消す。相手の分には触れない', () async {
      await db.doc('pairs/pair/busy/bob').set({
        'days': ['2024-05-04'],
      });
      await r.setBusyDays({DateTime(2024, 5, 11), DateTime(2024, 5, 5)});
      await pumpEventQueue();
      expect(now().busy['alice'], {
        DateTime(2024, 5, 5),
        DateTime(2024, 5, 11),
      });
      await r.setBusyDays({DateTime(2024, 5, 12)});
      await pumpEventQueue();
      expect(now().busy['alice'], {DateTime(2024, 5, 12)});
      await r.setBusyDays(null);
      await pumpEventQueue();
      expect(now().busy.containsKey('alice'), isFalse);
      expect(now().busy['bob'], {DateTime(2024, 5, 4)});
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
          r.joinPair(code: 'ABC234', myName: 'けんた'),
          throwsA(
            isA<PairJoinException>().having((e) => e.error, errorCode, error),
          ),
        );
      }
    });
  });
}
