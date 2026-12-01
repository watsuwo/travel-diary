import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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
    await ctrl.createPair(
      myName: 'さき',
      birthday: DateTime(1998, 6, 1),
      startedOn: DateTime(2024, 4, 1, 15),
    );
    final pair = repo.data!.pair!;
    expect(pair.members, ['me']);
    expect(pair.startedOn, DateTime(2024, 4, 1));
    expect(pair.inviteCode, matches(RegExp(r'^[A-HJKMNP-Z2-9]{10}$')));
    // 誕生日は、はじめに自分の記念日として登録する
    final day = repo.data!.specialDays.single;
    expect(day.kind, SpecialDayKind.birthday);
    expect(day.title, 'さき');
    expect(day.date, DateTime(1998, 6, 1));
    expect(day.createdBy, 'me');
  });

  test('付き合った日は、はじめに入れなくてよい。あとから入れられる', () async {
    final (_, ctrl, repo) = await make(const AppData(uid: 'me'));
    await ctrl.createPair(myName: 'さき', birthday: DateTime(1998, 6, 1));
    expect(repo.data!.pair!.startedOn, isNull);
    await ctrl.updatePair(startedOn: DateTime(2024, 4, 1, 15));
    expect(repo.data!.pair!.startedOn, DateTime(2024, 4, 1));
  });

  test('招待コードを再発行すると、新しいコードと発行した時刻になる', () async {
    final (_, ctrl, repo) = await make(const AppData(uid: 'me'));
    await ctrl.createPair(
      myName: 'さき',
      birthday: DateTime(1998, 6, 1),
      startedOn: DateTime(2024, 4, 1),
    );
    final before = repo.data!.pair!;
    expect(before.inviteIssuedAt, isNotNull);
    expect(before.inviteExpired(DateTime.now()), isFalse);
    await ctrl.reissueInviteCode();
    final after = repo.data!.pair!;
    expect(after.inviteCode, isNot(before.inviteCode));
    expect(after.inviteCode, matches(RegExp(r'^[A-HJKMNP-Z2-9]{10}$')));
    expect(after.inviteIssuedAt!.isBefore(before.inviteIssuedAt!), isFalse);
  });

  test('行きたい場所から予定にすると、住所を引き継ぐ', () async {
    final (_, ctrl, repo) = await make(seededData());
    final place = await ctrl.addPlace(
      name: 'カフェ',
      tag: PlaceTag.food,
      address: '鎌倉',
    );
    await ctrl.addPlan(
      title: place.name,
      date: DateTime(2024, 5, 4, 9),
      fromPlace: place,
    );
    final plan = repo.data!.plans.single;
    expect(plan.date, DateTime(2024, 5, 4));
    expect(plan.address, '鎌倉');
    expect(plan.firstPlaceId, place.id);
  });

  test('作るときは作った時刻と直した時刻に今を入れ、直すときは直した時刻だけを変える', () async {
    var now = DateTime(2024, 5, 1, 10);
    final repo = MemoryAppRepository(seededData());
    final c = ProviderContainer(
      overrides: testOverrides(repo: repo, photoRoot: root, clock: () => now),
    );
    addTearDown(c.dispose);
    await c.read(appControllerProvider.future);
    final ctrl = c.read(appControllerProvider.notifier);

    final created = DateTime(2024, 5, 1, 10);
    final place = await ctrl.addPlace(name: 'カフェ', tag: PlaceTag.food);
    final plan = await ctrl.addPlan(title: '鎌倉', date: DateTime(2024, 5, 4));
    final memory = await ctrl.addMemory(
      title: '花火',
      date: DateTime(2024, 4, 20),
    );
    final day = await ctrl.addAnniversary(
      title: '初めて会った日',
      date: DateTime(2023, 12, 24),
    );
    for (final (c, u) in [
      (place.createdAt, place.updatedAt),
      (plan.createdAt, plan.updatedAt),
      (memory.createdAt, memory.updatedAt),
      (day.createdAt, day.updatedAt),
    ]) {
      expect(c, created);
      expect(u, created);
    }

    now = DateTime(2024, 5, 2, 9);
    final later = DateTime(2024, 5, 2, 9);
    await ctrl.updatePlace(place.copyWith(name: '海辺のカフェ'));
    await ctrl.updatePlan(
      plan,
      title: '江ノ島',
      date: DateTime(2024, 5, 5),
      places: const [],
    );
    await ctrl.updateMemory(
      memory,
      title: '花火大会',
      date: DateTime(2024, 4, 21),
      placeIds: const [],
    );
    await ctrl.updateAnniversary(
      day,
      title: '初めてのデート',
      date: DateTime(2023, 12, 25),
    );
    final d = repo.data!;
    for (final (c, u) in [
      (d.places.single.createdAt, d.places.single.updatedAt),
      (d.plans.single.createdAt, d.plans.single.updatedAt),
      (d.memories.single.createdAt, d.memories.single.updatedAt),
      (d.specialDays.single.createdAt, d.specialDays.single.updatedAt),
    ]) {
      expect(c, created);
      expect(u, later);
    }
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

  // 行きたい場所・予定・思い出・記念日の、作る・直す・消す (画面の操作が呼ぶ AppController の入口)。
  // 画面にある値の変わり方と、保存先に書かれる値が一致することを見る。
  group('作る・直す・消す', () {
    test('行きたい場所: 作る・直す (位置は消せる)・消す', () async {
      final (c, ctrl, repo) = await make(seededData());
      final place = await ctrl.addPlace(
        name: 'カフェ',
        tag: PlaceTag.food,
        location: const PlaceLocation(35.1, 139.2),
      );
      expect(repo.data!.places.single.location, isNotNull);
      expect(repo.data!.places.single.addedBy, 'me');

      await ctrl.updatePlace(
        place.copyWith(
          name: '海辺のカフェ',
          tag: PlaceTag.other,
          clearLocation: true,
        ),
      );
      final saved = repo.data!.places.single;
      expect(saved.name, '海辺のカフェ');
      expect(saved.tag, PlaceTag.other);
      expect(saved.location, isNull);
      // 画面が見る状態にも反映される
      expect(c.read(appControllerProvider).value!.places.single.name, '海辺のカフェ');

      await ctrl.deletePlace(place.id);
      expect(repo.data!.places, isEmpty);
    });

    test('予定: 作る・直す (行きたい場所の付け外し)・消す', () async {
      final (_, ctrl, repo) = await make(seededData());
      final place = await ctrl.addPlace(
        name: '美術館',
        tag: PlaceTag.other,
        address: '上野',
      );
      final plan = await ctrl.addPlan(
        title: '美術館',
        date: DateTime(2024, 5, 4, 15),
        fromPlace: place,
      );
      expect(repo.data!.plans.single.date, DateTime(2024, 5, 4));
      expect(repo.data!.plans.single.address, '上野');

      await ctrl.updatePlan(
        plan,
        title: '美術館めぐり',
        date: DateTime(2024, 5, 5),
        places: [place],
      );
      var p = repo.data!.plans.single;
      expect(p.title, '美術館めぐり');
      expect(p.date, DateTime(2024, 5, 5));
      // 同じ場所のままなら、住所はそのまま
      expect(p.address, '上野');

      // 行きたい場所を外すと、住所も外れる
      await ctrl.updatePlan(
        p,
        title: '美術館めぐり',
        date: DateTime(2024, 5, 5),
        places: const [],
      );
      p = repo.data!.plans.single;
      expect(p.firstPlaceId, isNull);
      expect(p.address, '');

      await ctrl.deletePlan(plan.id);
      expect(repo.data!.plans, isEmpty);
    });

    test('思い出: 作る・直す (写真・予定とのつながりはそのまま)・消す', () async {
      final (_, ctrl, repo) = await make(seededData());
      final plan = await ctrl.addPlan(title: '花火', date: DateTime(2024, 4, 20));
      final m = await ctrl.addMemory(
        title: '花火',
        date: DateTime(2024, 4, 20),
        fromPlan: plan,
      );
      expect(repo.data!.memories.single.planId, plan.id);

      await ctrl.updateMemory(
        m,
        title: '花火大会',
        date: DateTime(2024, 4, 21),
        placeIds: const [],
      );
      final saved = repo.data!.memories.single;
      expect(saved.title, '花火大会');
      expect(saved.date, DateTime(2024, 4, 21));
      expect(saved.planId, plan.id);
      expect(saved.createdBy, 'me');

      await ctrl.deleteMemory(m.id);
      expect(repo.data!.memories, isEmpty);
      // 元の予定は消えない
      expect(repo.data!.plans, hasLength(1));
    });

    test('自分の誕生日: なければ登録し、あれば日付を直す。呼び名を変えると誕生日の名前もそろう', () async {
      final (_, ctrl, repo) = await make(seededData(withPartner: true));
      await ctrl.setMyBirthday(DateTime(1995, 8, 1, 9));
      final saved = repo.data!.specialDays.single;
      expect(saved.kind, SpecialDayKind.birthday);
      expect(saved.title, 'さき');
      expect(saved.date, DateTime(1995, 8, 1));
      expect(saved.createdBy, 'me');
      expect(saved.yearly, isTrue);

      await ctrl.setMyBirthday(DateTime(1995, 8, 2));
      expect(repo.data!.specialDays.single.id, saved.id);
      expect(repo.data!.specialDays.single.date, DateTime(1995, 8, 2));

      await ctrl.updatePair(myName: 'さきちゃん');
      expect(repo.data!.specialDays.single.title, 'さきちゃん');
    });

    test('相手の誕生日は、自分の誕生日として扱わない', () async {
      final partners = SpecialDay(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'you-bd',
        kind: SpecialDayKind.birthday,
        title: 'けんた',
        date: DateTime(1994, 1, 1),
        createdBy: 'you',
      );
      final (_, ctrl, repo) = await make(
        seededData(withPartner: true).copyWith(specialDays: [partners]),
      );
      await ctrl.setMyBirthday(DateTime(1995, 8, 1));
      await ctrl.updatePair(myName: 'さきちゃん');
      expect(repo.data!.specialDays, hasLength(2));
      expect(
        repo.data!.specialDays.firstWhere((d) => d.id == 'you-bd'),
        partners,
      );
    });

    test('行きたい場所を消しても、それを指す予定・思い出は残り、場所だけがなくなる', () async {
      final (c, ctrl, repo) = await make(seededData());
      final place = await ctrl.addPlace(name: 'カフェ', tag: PlaceTag.food);
      final plan = await ctrl.addPlan(
        title: 'カフェ',
        date: DateTime(2024, 5, 4),
        fromPlace: place,
      );
      await ctrl.addMemory(
        title: 'カフェ',
        date: DateTime(2024, 5, 4),
        fromPlan: plan,
      );
      await ctrl.deletePlace(place.id);
      final d = c.read(appControllerProvider).value!;
      expect(repo.data!.plans, hasLength(1));
      expect(repo.data!.memories, hasLength(1));
      expect(d.placeById(place.id), isNull);
      expect(d.plans.single.firstPlaceId, place.id);
    });
  });
}
