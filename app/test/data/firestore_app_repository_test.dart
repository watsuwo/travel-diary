import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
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

/// Cloud Functions の joinPair の代わり。サーバーと同じように members と users/{uid} を書く。
Future<void> _serverJoin(
  FakeFirebaseFirestore db,
  String uid,
  String code,
  String name,
) async {
  final invite = await db.doc('invites/$code').get();
  final pairId = invite.data()!['pairId'] as String;
  await db.doc('pairs/$pairId').update({
    'members': [
      ...?(await db.doc('pairs/$pairId').get()).data()!['members'] as List?,
      uid,
    ],
    'names.$uid': name,
  });
  await db.doc('users/$uid').set({'pairId': pairId});
  await db.doc('invites/$code').delete();
}

final _pair = Pair(
  id: 'pair1',
  members: const ['alice'],
  names: const {'alice': 'さき'},
  startedOn: DateTime(2024, 4, 1),
  inviteCode: 'ABC234',
);

Place _place(String id, {Set<String> hearts = const {'alice'}}) => Place(
  id: id,
  name: 'カフェ',
  tag: PlaceTag.food,
  addedBy: 'alice',
  createdAt: DateTime(2024, 5, 1, 10),
  address: '鎌倉',
  hearts: hearts,
);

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

  FirestoreAppRepository repo(
    String uid, {
    JoinPairCall? join,
    List<Object>? writeErrors,
  }) => FirestoreAppRepository(
    db: db,
    auth: _FakeAuth(uid),
    joinPairCall:
        join ??
        ({required code, required name}) => _serverJoin(db, uid, code, name),
    onWriteError: (e, _) => writeErrors?.add(e),
  );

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

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('ペアがまだなければ、uid だけのデータが流れる', () async {
    final now = await follow(repo('alice'));
    expect(now().uid, 'alice');
    expect(now().pair, isNull);
  });

  test('ペアを作ると、ペア・招待コードの索引・自分のペアが書かれ、ペアが流れる', () async {
    final alice = repo('alice');
    final now = await follow(alice);
    await alice.createPair(_pair);
    await settle();

    expect(now().pair!.id, 'pair1');
    expect(now().pair!.inviteCode, 'ABC234');
    expect((await db.doc('users/alice').get()).data(), {'pairId': 'pair1'});
    expect((await db.doc('invites/ABC234').get()).data(), {
      'pairId': 'pair1',
      'createdBy': 'alice',
    });
    // 文書の項目は端末に保存する JSON と同じ (id は文書の ID に持つ)
    final pairDoc = (await db.doc('pairs/pair1').get()).data()!;
    expect(pairDoc, {..._pair.toJson()}..remove('id'));
  });

  test('相手が招待コードで加わると、互いの変更が相手の側に届く', () async {
    final alice = repo('alice');
    final aliceNow = await follow(alice);
    await alice.createPair(_pair);
    await settle();
    await alice.addPlace(_place('p1'));
    await settle();

    final bob = repo('bob');
    final bobNow = await follow(bob);
    expect(bobNow().pair, isNull);

    await bob.joinPair(code: ' abc234 ', myName: 'けんた');
    await settle();
    // 加わる前に相手が貯めていた場所も見える
    expect(bobNow().pair!.members, ['alice', 'bob']);
    expect(bobNow().pair!.names, {'alice': 'さき', 'bob': 'けんた'});
    expect(bobNow().places.single.name, 'カフェ');
    expect(aliceNow().pair!.isComplete, isTrue);

    // 相手が足した予定・思い出がこちらに届く
    await bob.addPlan(
      Plan(
        id: 'plan1',
        title: 'カフェ',
        date: DateTime(2024, 5, 4),
        createdBy: 'bob',
        placeId: 'p1',
      ),
    );
    await bob.addMemory(
      Memory(
        id: 'm1',
        title: '水族館',
        date: DateTime(2024, 4, 20),
        createdBy: 'bob',
        photos: const ['pairs/pair1/memories/m1/1.jpg'],
      ),
    );
    await settle();
    expect(aliceNow().plans.single.date, DateTime(2024, 5, 4));
    expect(aliceNow().memories.single.photos, [
      'pairs/pair1/memories/m1/1.jpg',
    ]);

    // 相手が足した誕生日が届く。こちらで直すと相手にも届き、消すと消える
    SpecialDay birthday(String title) => SpecialDay(
      id: 'sd1',
      kind: SpecialDayKind.birthday,
      title: title,
      date: DateTime(1998, 8, 1),
      createdBy: 'bob',
    );
    await bob.saveSpecialDay(birthday('けんた'));
    await settle();
    expect(aliceNow().specialDays.single.date, DateTime(1998, 8, 1));
    expect(aliceNow().specialDays.single.kind, SpecialDayKind.birthday);
    await alice.saveSpecialDay(birthday('ケンタ'));
    await settle();
    expect(bobNow().specialDays.single.title, 'ケンタ');
    await alice.deleteSpecialDay('sd1');
    await settle();
    expect(bobNow().specialDays, isEmpty);

    // 消すと相手の側からも消える
    await alice.deletePlan('plan1');
    await alice.deleteMemory('m1');
    await alice.deletePlace('p1');
    await settle();
    expect(bobNow().plans, isEmpty);
    expect(bobNow().memories, isEmpty);
    expect(bobNow().places, isEmpty);
  });

  group('ペアの解除', () {
    Future<
      (
        FirestoreAppRepository,
        AppData Function(),
        FirestoreAppRepository,
        AppData Function(),
      )
    >
    paired() async {
      final alice = repo('alice');
      final aliceNow = await follow(alice);
      await alice.createPair(_pair);
      await settle();
      final bob = repo('bob');
      final bobNow = await follow(bob);
      await bob.joinPair(code: 'ABC234', myName: 'けんた');
      await settle();
      return (alice, aliceNow, bob, bobNow);
    }

    test('一方が解除すると、相手の側にも解除が届く。時刻はサーバーの Timestamp で書く', () async {
      final (alice, aliceNow, _, bobNow) = await paired();
      expect(bobNow().pair!.isUnpaired, isFalse);
      // 作ったペアには解除の項目を書かない (定期削除の検索に出てこない)
      final before = (await db.doc('pairs/pair1').get()).data()!;
      expect(before.containsKey('unpairedAt'), isFalse);

      await alice.unpair(at: DateTime(2000));
      await settle();

      final doc = (await db.doc('pairs/pair1').get()).data()!;
      expect(doc['unpairedAt'], isA<Timestamp>());
      expect(doc['unpairedBy'], 'alice');
      // 端末の時刻 (2000 年) ではなく、サーバーの時刻
      expect((doc['unpairedAt'] as Timestamp).toDate().year, greaterThan(2000));
      expect(doc['members'], ['alice', 'bob']);

      expect(bobNow().pair!.isUnpaired, isTrue);
      expect(bobNow().pair!.unpairedBy, 'alice');
      expect(
        bobNow().pair!.unpairedAt,
        (doc['unpairedAt'] as Timestamp).toDate(),
      );
      expect(aliceNow().pair!.isUnpaired, isTrue);
    });

    test('ペアから抜けると、自分だけペアリングの前に戻る。ペアのデータは残す', () async {
      final (alice, aliceNow, _, bobNow) = await paired();
      await alice.addPlace(_place('p1'));
      await alice.unpair(at: DateTime(2024, 5, 1));
      await settle();

      await alice.leavePair();
      await settle();
      expect(aliceNow().pair, isNull);
      expect(aliceNow().places, isEmpty);
      expect((await db.doc('users/alice').get()).data(), isEmpty);
      // 相手の側は解除済みのまま。ペアの文書と場所は 30 日後に Cloud Functions が消す
      expect(bobNow().pair!.isUnpaired, isTrue);
      expect(bobNow().places, hasLength(1));
      expect((await db.doc('pairs/pair1').get()).exists, isTrue);
    });
  });

  test('「予定あり」の日は自分の文書 (busy/{uid}) に日付だけを書き、相手の分も届く。null で消す', () async {
    final alice = repo('alice');
    final aliceNow = await follow(alice);
    await alice.createPair(_pair);
    await settle();
    final bob = repo('bob');
    final bobNow = await follow(bob);
    await bob.joinPair(code: 'ABC234', myName: 'けんた');
    await settle();

    await alice.setBusyDays({DateTime(2024, 5, 5), DateTime(2024, 5, 4)});
    await settle();
    final doc = (await db.doc('pairs/pair1/busy/alice').get()).data()!;
    expect(doc['days'], ['2024-05-04', '2024-05-05']);
    expect(doc.keys.toSet(), {'days', 'updatedAt'});
    expect(bobNow().busy['alice'], {
      DateTime(2024, 5, 4),
      DateTime(2024, 5, 5),
    });

    await bob.setBusyDays({DateTime(2024, 5, 11)});
    await alice.setBusyDays(null);
    await settle();
    expect(aliceNow().busy, {
      'bob': {DateTime(2024, 5, 11)},
    });
    expect((await db.doc('pairs/pair1/busy/alice').get()).exists, isFalse);
  });

  test('答え合わせの質問: 答えと「だれがいつ答えたか」を書き、ふたりとも答えたら相手の答えが届く', () async {
    final alice = repo('alice');
    final aliceNow = await follow(alice);
    await alice.createPair(_pair);
    await settle();
    final bob = repo('bob');
    final bobNow = await follow(bob);
    await bob.joinPair(code: 'ABC234', myName: 'けんた');
    await settle();

    await alice.answerQuestion(
      Answer(
        questionId: 'q001',
        uid: 'alice',
        text: '白浜の海',
        answeredAt: DateTime(2024, 5, 1, 20),
      ),
    );
    await settle();
    expect((await db.doc('pairs/pair1/answers/q001_alice').get()).data(), {
      'questionId': 'q001',
      'uid': 'alice',
      'text': '白浜の海',
      'answeredAt': DateTime(2024, 5, 1, 20).toIso8601String(),
    });
    expect((await db.doc('pairs/pair1/questions/q001').get()).data(), {
      'answeredOn': {'alice': '2024-05-01'},
    });
    // 相手には「答えた」ことだけが届き、答えは届かない
    expect(bobNow().questionProgress['q001'], {'alice': DateTime(2024, 5, 1)});
    expect(bobNow().answers, isEmpty);
    expect(aliceNow().answers.single.text, '白浜の海');

    await bob.answerQuestion(
      Answer(
        questionId: 'q001',
        uid: 'bob',
        text: 'おばあちゃんちの川',
        answeredAt: DateTime(2024, 5, 2, 8),
      ),
    );
    await settle();
    await settle();
    // 自分のキーだけを merge で書くので、相手の分は消えない
    expect((await db.doc('pairs/pair1/questions/q001').get()).data(), {
      'answeredOn': {'alice': '2024-05-01', 'bob': '2024-05-02'},
    });
    expect(
      {for (final a in bobNow().answers) a.uid: a.text},
      {'alice': '白浜の海', 'bob': 'おばあちゃんちの川'},
    );
    expect(
      {for (final a in aliceNow().answers) a.uid: a.text},
      {'alice': '白浜の海', 'bob': 'おばあちゃんちの川'},
    );
  });

  test('ハートは自分の分だけを付け外しし、相手のハートを消さない', () async {
    final alice = repo('alice');
    final aliceNow = await follow(alice);
    await alice.createPair(_pair);
    await settle();
    await alice.addPlace(_place('p1', hearts: const {}));
    await settle();
    final bob = repo('bob');
    final bobNow = await follow(bob);
    await bob.joinPair(code: 'ABC234', myName: 'けんた');
    await settle();

    await alice.setHeart('p1', on: true);
    await bob.setHeart('p1', on: true);
    await settle();
    expect(aliceNow().places.single.hearts, {'alice', 'bob'});
    expect(aliceNow().places.single.isMatchedIn(aliceNow().pair!), isTrue);

    // 古いハートのまま中身を書き換えても、ハートは変わらない
    await alice.updatePlace(
      _place('p1', hearts: const {}).copyWith(memo: '朝が空いてる'),
    );
    await bob.setHeart('p1', on: false);
    await settle();
    expect(bobNow().places.single.memo, '朝が空いてる');
    expect(bobNow().places.single.hearts, {'alice'});
  });

  test('呼び名・付き合った日は、その項目だけを書き換える', () async {
    final alice = repo('alice');
    final now = await follow(alice);
    await alice.createPair(_pair);
    await settle();
    await alice.updatePair(myName: 'さきちゃん');
    await alice.updatePair(startedOn: DateTime(2024, 3, 31));
    await settle();
    expect(now().pair!.names, {'alice': 'さきちゃん'});
    expect(now().pair!.startedOn, DateTime(2024, 3, 31));
    expect(
      (await db.doc('pairs/pair1').get()).data()!['startedOn'],
      '2024-03-31',
    );
  });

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
    final now = await follow(repo('alice'));
    expect(now().pair!.inviteCode, '');
    expect(now().places.single.tag, PlaceTag.outing);
    expect(now().places.single.hearts, isEmpty);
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
