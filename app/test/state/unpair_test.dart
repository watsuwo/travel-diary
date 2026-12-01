// ペア解除: 解除・自分の投稿の書き出し・30 日後の削除。
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/domain/export.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/state/app_controller.dart';
import 'package:path/path.dart' as p;

import '../support/fakes.dart';

void main() {
  late Directory root;
  late Directory exportRoot;
  setUp(() {
    root = Directory.systemTemp.createTempSync('odekake');
    exportRoot = Directory.systemTemp.createTempSync('export');
  });
  tearDown(() {
    root.deleteSync(recursive: true);
    exportRoot.deleteSync(recursive: true);
  });

  Future<(AppController, MemoryAppRepository)> make(
    AppData? data, {
    DateTime? now,
  }) async {
    final repo = MemoryAppRepository(data);
    final c = ProviderContainer(
      overrides: testOverrides(
        repo: repo,
        photoRoot: root,
        now: now,
        exportRoot: exportRoot,
      ),
    );
    addTearDown(c.dispose);
    await c.read(appControllerProvider.future);
    return (c.read(appControllerProvider.notifier), repo);
  }

  /// 自分 (me) と相手 (you) の投稿が混ざったデータ。写真は root に置く。
  AppData mixedData() {
    File(p.join(root.path, 'photos', 'm-me', '1.jpg'))
      ..createSync(recursive: true)
      ..writeAsBytesSync([1, 2, 3]);
    File(p.join(root.path, 'photos', 'm-you', '1.jpg'))
      ..createSync(recursive: true)
      ..writeAsBytesSync([9]);
    return seededData(withPartner: true).copyWith(
      places: [
        Place(
          updatedAt: DateTime(2024, 4, 10),
          id: 'pl-me',
          name: 'カフェ',
          tag: PlaceTag.food,
          addedBy: 'me',
          createdAt: DateTime(2024, 4, 10),
        ),
        Place(
          updatedAt: DateTime(2024, 4, 11),
          id: 'pl-you',
          name: 'ラーメン',
          tag: PlaceTag.food,
          addedBy: 'you',
          createdAt: DateTime(2024, 4, 11),
        ),
      ],
      plans: [
        Plan(
          createdAt: DateTime(2024),
          updatedAt: DateTime(2024),
          id: 'pn-me',
          title: '水族館',
          date: DateTime(2024, 4, 20),
          createdBy: 'me',
        ),
        Plan(
          createdAt: DateTime(2024),
          updatedAt: DateTime(2024),
          id: 'pn-you',
          title: '映画',
          date: DateTime(2024, 4, 21),
          createdBy: 'you',
        ),
      ],
      memories: [
        Memory(
          createdAt: DateTime(2024),
          updatedAt: DateTime(2024),
          id: 'm-me',
          title: '水族館',
          date: DateTime(2024, 4, 20),
          createdBy: 'me',
          photos: const ['photos/m-me/1.jpg'],
        ),
        Memory(
          createdAt: DateTime(2024),
          updatedAt: DateTime(2024),
          id: 'm-you',
          title: '映画',
          date: DateTime(2024, 4, 21),
          createdBy: 'you',
          photos: const ['photos/m-you/1.jpg'],
        ),
      ],
    );
  }

  test('解除は一方だけででき、解除した時刻と人が残る。投稿はそのまま', () async {
    final (ctrl, repo) = await make(mixedData());
    await ctrl.unpair();
    final pair = repo.data!.pair!;
    expect(pair.isUnpaired, isTrue);
    expect(pair.unpairedAt, fixedToday);
    expect(pair.unpairedBy, 'me');
    expect(pair.members, ['me', 'you']);
    expect(repo.data!.memories, hasLength(2));
  });

  test('書き出すのは自分が作ったものと、その写真だけ', () async {
    final (ctrl, _) = await make(mixedData());
    await ctrl.unpair();
    final result = await ctrl.exportMyPosts();
    final paths = result.paths;
    expect(result.missingPhotos, 0);

    expect(paths.map(p.basename), [exportJsonName, 'm-me-1.jpg']);
    expect(File(paths[1]).readAsBytesSync(), [1, 2, 3]);

    final json =
        jsonDecode(File(paths[0]).readAsStringSync()) as Map<String, Object?>;
    List<Object?> ids(String key) => [
      for (final e in json[key]! as List<Object?>)
        (e! as Map<String, Object?>)['id'],
    ];
    expect(ids('places'), ['pl-me']);
    expect(ids('plans'), ['pn-me']);
    expect(ids('memories'), ['m-me']);
    final place = (json['places']! as List<Object?>).single! as Map;
    expect(place.containsKey('hearts'), isFalse);
    final memory = (json['memories']! as List<Object?>).single! as Map;
    expect(memory['photos'], ['m-me-1.jpg']);
    expect(json['uid'], 'me');
    expect(jsonEncode(json), isNot(contains('ラーメン')));
    expect(jsonEncode(json), isNot(contains('映画')));
  });

  test('2 回書き出しても、前のファイルは混ざらない', () async {
    final (ctrl, _) = await make(mixedData());
    await ctrl.exportMyPosts();
    final stale = File(p.join(exportRoot.path, 'odekake-export', 'old.jpg'))
      ..writeAsBytesSync([0]);
    final result = await ctrl.exportMyPosts();
    expect(result.paths, hasLength(2));
    expect(stale.existsSync(), isFalse);
  });

  test('消えた写真があっても、ほかのものは書き出し、その数を返す', () async {
    final (ctrl, _) = await make(mixedData());
    File(p.join(root.path, 'photos', 'm-me', '1.jpg')).deleteSync();
    final result = await ctrl.exportMyPosts();
    expect(result.paths.map(p.basename), [exportJsonName]);
    expect(result.missingPhotos, 1);
  });

  AppData unpairedOn(DateTime at) {
    final d = mixedData();
    return d.copyWith(
      pair: d.pair!.unpair(by: 'you', at: at),
    );
  }

  test('解除から 30 日たっていなければ、起動しても消さない', () async {
    final at = DateTime(2024, 5, 1, 10);
    final (_, repo) = await make(
      unpairedOn(at),
      now: at.add(const Duration(days: 30, milliseconds: -1)),
    );
    expect(repo.data!.pair, isNotNull);
    expect(repo.data!.memories, hasLength(2));
    expect(File(p.join(root.path, 'photos/m-me/1.jpg')).existsSync(), isTrue);
  });

  test('解除から 30 日たっていたら、起動したときにデータと写真を消す', () async {
    final at = DateTime(2024, 5, 1, 10);
    final (_, repo) = await make(
      unpairedOn(at),
      now: at.add(const Duration(days: 30)),
    );
    expect(repo.data!.uid, 'me');
    expect(repo.data!.pair, isNull);
    expect(repo.data!.places, isEmpty);
    expect(repo.data!.plans, isEmpty);
    expect(repo.data!.memories, isEmpty);
    expect(Directory(p.join(root.path, 'photos')).existsSync(), isFalse);
  });

  test('解除していないペアは、何日たっても消さない', () async {
    final (_, repo) = await make(mixedData(), now: DateTime(2030, 1, 1));
    expect(repo.data!.pair, isNotNull);
    expect(repo.data!.memories, hasLength(2));
  });

  test('はじめからやり直すと、データと写真を消してペアリングの前に戻る', () async {
    final (ctrl, repo) = await make(mixedData());
    await ctrl.unpair();
    await ctrl.startOver();
    expect(repo.data!.uid, 'me');
    expect(repo.data!.pair, isNull);
    expect(repo.data!.memories, isEmpty);
    expect(Directory(p.join(root.path, 'photos')).existsSync(), isFalse);
  });
}
