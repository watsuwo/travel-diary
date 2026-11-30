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

  test('予定・思い出の編集は、アプリが書ける項目だけを書く (週末の案の項目・写真・作った人はそのまま)', () async {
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
        placeId: 'p9',
        note: 'たのしかった',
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
    expect(m['placeId'], 'p9');
    expect(m['createdBy'], 'bob');
    expect(m['photos'], ['pairs/pair/memories/m1/1.jpg']);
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
