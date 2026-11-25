import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/data/auth_service.dart';
import 'package:odekake_techo/data/firestore_app_repository.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/state/app_controller.dart';
import 'package:path/path.dart' as p;

import '../support/fakes.dart';

void main() {
  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('odekake'));
  tearDown(() => root.deleteSync(recursive: true));

  Future<(ProviderContainer, AppController, MemoryAppRepository)> make([
    AppData? data,
  ]) async {
    final repo = MemoryAppRepository(data);
    final c = ProviderContainer(
      overrides: testOverrides(repo: repo, photoRoot: root),
    );
    addTearDown(c.dispose);
    await c.read(appControllerProvider.future);
    return (c, c.read(appControllerProvider.notifier), repo);
  }

  test('初めての起動で uid を作って保存する', () async {
    final (_, _, repo) = await make();
    expect(repo.data!.uid, hasLength(20));
    expect(repo.data!.pair, isNull);
  });

  test('ペアは自分だけで作られ、招待コードは読み間違えやすい文字を含まない', () async {
    final (_, ctrl, repo) = await make(const AppData(uid: 'me'));
    await ctrl.createPair(myName: 'さき', startedOn: DateTime(2024, 4, 1, 15));
    final pair = repo.data!.pair!;
    expect(pair.members, ['me']);
    expect(pair.startedOn, DateTime(2024, 4, 1));
    expect(pair.inviteCode, matches(RegExp(r'^[A-HJKMNP-Z2-9]{6}$')));
  });

  test('ハートは付け外しできる', () async {
    final (_, ctrl, repo) = await make(seededData());
    final place = await ctrl.addPlace(name: 'カフェ', tag: PlaceTag.food);
    expect(repo.data!.places.single.hearts, {'me'});
    await ctrl.toggleHeart(place.id);
    expect(repo.data!.places.single.hearts, isEmpty);
    await ctrl.toggleHeart(place.id);
    expect(repo.data!.places.single.hearts, {'me'});
  });

  test('行きたい場所から予定にすると、住所とメモを引き継ぐ', () async {
    final (_, ctrl, repo) = await make(seededData());
    final place = await ctrl.addPlace(
      name: 'カフェ',
      tag: PlaceTag.food,
      address: '鎌倉',
      memo: '朝が空いてる',
    );
    await ctrl.addPlan(
      title: place.name,
      date: DateTime(2024, 5, 4, 9),
      fromPlace: place,
    );
    final plan = repo.data!.plans.single;
    expect(plan.date, DateTime(2024, 5, 4));
    expect(plan.address, '鎌倉');
    expect(plan.memo, '朝が空いてる');
    expect(plan.placeId, place.id);
  });

  test('思い出の写真はアプリのフォルダに写し、相対パスで持つ。消すと写真も消える', () async {
    final (_, ctrl, repo) = await make(seededData());
    final src = File(p.join(root.path, 'picked.JPG'))
      ..writeAsBytesSync([1, 2, 3]);
    final m = await ctrl.addMemory(
      title: '水族館',
      date: DateTime(2024, 5, 1),
      photoSources: [src.path],
    );
    final rel = repo.data!.memories.single.photos.single;
    expect(p.isRelative(rel), isTrue);
    expect(rel, 'photos/${m.id}/1.jpg');
    expect(File(p.join(root.path, rel)).readAsBytesSync(), [1, 2, 3]);

    await ctrl.deleteMemory(m.id);
    expect(repo.data!.memories, isEmpty);
    expect(Directory(p.join(root.path, 'photos', m.id)).existsSync(), isFalse);
  });

  test('Firestore につないだとき、相手の変更が届くと状態が変わる', () async {
    final db = FakeFirebaseFirestore();
    final c = ProviderContainer(
      overrides: testOverrides(
        repo: FirestoreAppRepository(
          db: db,
          auth: _FakeAuth('me'),
          joinPairCall: ({required code, required name}) async {},
        ),
        photoRoot: root,
      ),
    );
    addTearDown(c.dispose);
    final ctrl = c.read(appControllerProvider.notifier);
    expect((await c.read(appControllerProvider.future)).uid, 'me');

    await ctrl.createPair(myName: 'さき', startedOn: DateTime(2024, 4, 1));
    await pumpEventQueue();
    final pairId = c.read(appControllerProvider).requireValue.pair!.id;

    // 相手 (you) が加わり、行きたい場所を足した (相手の端末から書かれたもの)
    await db.doc('pairs/$pairId').update({
      'members': ['me', 'you'],
      'names.you': 'けんた',
    });
    await db.doc('pairs/$pairId/places/p1').set({
      'name': '水族館',
      'tag': 'outing',
      'addedBy': 'you',
      'createdAt': '2024-05-01T10:00:00.000',
      'hearts': ['you'],
    });
    await pumpEventQueue();

    final data = c.read(appControllerProvider).requireValue;
    expect(data.pair!.partnerOf('me'), 'you');
    expect(data.places.single.name, '水族館');

    // 自分がハートを付けるとマッチ
    await ctrl.toggleHeart('p1');
    await pumpEventQueue();
    final after = c.read(appControllerProvider).requireValue;
    expect(after.places.single.isMatchedIn(after.pair!), isTrue);
    expect((await db.doc('pairs/$pairId/places/p1').get()).data()!['hearts'], [
      'you',
      'me',
    ]);
  });
}

class _FakeAuth implements AuthService {
  _FakeAuth(this.uid);
  final String uid;
  @override
  Future<String> signIn() async => uid;
}
