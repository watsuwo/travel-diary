import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/data/app_repository.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('保存したものを読み戻せる', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = LocalAppRepository(await SharedPreferences.getInstance());
    expect(await repo.load(), isNull);
    await repo.save(const AppData(uid: 'me'));
    expect((await repo.load())!.uid, 'me');
  });

  test('読めないデータは消さずに退避して、エラーにする', () async {
    SharedPreferences.setMockInitialValues({LocalAppRepository.key: '{broken'});
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalAppRepository(prefs);
    await expectLater(repo.load(), throwsA(anything));
    expect(prefs.getString(LocalAppRepository.brokenKey), '{broken');
    expect(prefs.getString(LocalAppRepository.key), '{broken');
  });

  group('1 件ずつの書き込み', () {
    late LocalAppRepository repo;
    late List<AppData> seen;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      repo = LocalAppRepository(await SharedPreferences.getInstance());
      seen = [];
      repo.watch().listen(seen.add);
      await pumpEventQueue();
    });

    Place place(Set<String> hearts) => Place(
      id: 'p1',
      name: 'カフェ',
      tag: PlaceTag.food,
      addedBy: 'x',
      createdAt: DateTime(2024, 5, 1),
      hearts: hearts,
    );

    test('初めての起動で uid を作って保存し、書くたびに流れる', () async {
      final uid = seen.single.uid;
      expect(uid, hasLength(20));
      expect((await repo.load())!.uid, uid);
      await repo.addPlace(place({'x'}));
      expect(seen.last.places.single.name, 'カフェ');
      expect((await repo.load())!.places.single.name, 'カフェ');
    });

    test('ハートは自分の分だけ。中身の書き換えでハートは変わらない', () async {
      final me = seen.single.uid;
      await repo.addPlace(place({'x'}));
      await repo.setHeart('p1', on: true);
      expect(seen.last.places.single.hearts, {'x', me});
      await repo.updatePlace(place(const {}).copyWith(memo: 'メモ'));
      expect(seen.last.places.single.memo, 'メモ');
      expect(seen.last.places.single.hearts, {'x', me});
      await repo.setHeart('p1', on: false);
      expect(seen.last.places.single.hearts, {'x'});
    });

    test('招待コードでの参加は、サーバーにつないでいないのでできない', () async {
      expect(repo.canJoinByCode, isFalse);
      await expectLater(
        repo.joinPair(code: 'ABC234', myName: 'けんた'),
        throwsA(
          isA<PairJoinException>().having(
            (e) => e.error,
            'error',
            PairJoinError.serverRequired,
          ),
        ),
      );
    });
  });

  test('記念日 (誕生日など) を足し、同じ id で書き換え、消せる。再起動しても残る', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalAppRepository(prefs);
    SpecialDay day(String title) => SpecialDay(
      id: 'sd',
      kind: SpecialDayKind.other,
      title: title,
      date: DateTime(2023, 12, 24),
      createdBy: 'me',
    );
    await repo.saveSpecialDay(day('初めて会った日'));
    await repo.saveSpecialDay(day('はじめての旅行'));
    final reopened = await LocalAppRepository(prefs).watch().first;
    expect(reopened.specialDays.single.title, 'はじめての旅行');
    await repo.deleteSpecialDay('sd');
    expect(
      (await LocalAppRepository(prefs).watch().first).specialDays,
      isEmpty,
    );
  });

  test('読めないデータがあると watch はエラーにし、上書きしない', () async {
    SharedPreferences.setMockInitialValues({LocalAppRepository.key: '{broken'});
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalAppRepository(prefs);
    await expectLater(repo.watch().first, throwsA(anything));
    await expectLater(
      repo.addPlan(
        Plan(id: 'x', title: 't', date: DateTime(2024), createdBy: 'me'),
      ),
      throwsA(anything),
    );
    expect(prefs.getString(LocalAppRepository.key), '{broken');
  });
}
