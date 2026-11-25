// アプリの状態と操作。画面はここを通して読み書きする。
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/app_repository.dart';
import '../data/photo_store.dart';
import '../domain/export.dart';
import '../domain/models.dart';
import '../domain/retention.dart';

/// 保存先。main で上書きする (テストでは差し替える)。
final appRepositoryProvider = Provider<AppRepository>(
  (ref) => throw UnimplementedError('main で appRepositoryProvider を上書きする'),
);

/// 写真の置き場所。main で上書きする。
final photoStoreProvider = Provider<PhotoStore>(
  (ref) => throw UnimplementedError('main で photoStoreProvider を上書きする'),
);

/// いまの時刻。テストで日付を固定するために差し替える。
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// 書き出すファイルを一時的に置くフォルダ。共有シートに渡したら残しておく必要はないので一時フォルダにする。
/// テストでは差し替える。
final exportDirectoryProvider = Provider<Future<Directory> Function()>(
  (ref) => getTemporaryDirectory,
);

final appControllerProvider = AsyncNotifierProvider<AppController, AppData>(
  AppController.new,
);

final _random = Random.secure();

/// 重ならない ID (英数字 20 文字)。
String newId() {
  const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
  return List.generate(20, (_) => chars[_random.nextInt(chars.length)]).join();
}

/// 招待コード。読み間違えやすい文字 (0/O、1/I/L) を使わない。
String newInviteCode() {
  const chars = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  return List.generate(6, (_) => chars[_random.nextInt(chars.length)]).join();
}

class AppController extends AsyncNotifier<AppData> {
  AppRepository get _repo => ref.read(appRepositoryProvider);
  DateTime _now() => ref.read(clockProvider)();

  @override
  Future<AppData> build() async {
    final saved = await _repo.load();
    if (saved != null) {
      // ペア解除から 30 日たっていたら、起動したときに端末のデータも消す
      final at = saved.pair?.unpairedAt;
      if (at != null && isDeletable(at, _now())) return _clear(saved.uid);
      return saved;
    }
    final fresh = AppData(uid: newId());
    await _repo.save(fresh);
    return fresh;
  }

  AppData get _data => state.requireValue;

  /// 行きたい場所・予定・思い出・写真を消して、ペアリングの前に戻す。uid は残す。
  Future<AppData> _clear(String uid) async {
    await ref.read(photoStoreProvider).deleteAll();
    final fresh = AppData(uid: uid);
    await _repo.save(fresh);
    return fresh;
  }

  Future<void> _update(AppData Function(AppData d) f) async {
    final next = f(_data);
    state = AsyncData(next);
    await _repo.save(next);
  }

  /// 01 ペアリング: 自分だけのペアを作る (相手は招待コードで加わる)。
  Future<void> createPair({
    required String myName,
    required DateTime startedOn,
  }) => _update(
    (d) => d.copyWith(
      pair: Pair(
        id: newId(),
        members: [d.uid],
        names: {d.uid: myName},
        startedOn: dateOnly(startedOn),
        inviteCode: newInviteCode(),
      ),
    ),
  );

  Future<void> updatePair({String? myName, DateTime? startedOn}) =>
      _update((d) {
        final pair = d.pair!;
        return d.copyWith(
          pair: pair.copyWith(
            names: myName == null ? null : {...pair.names, d.uid: myName},
            startedOn: startedOn == null ? null : dateOnly(startedOn),
          ),
        );
      });

  /// 03 保存シート: 行きたい場所を足す。保存した人のハートを付けておく。
  Future<Place> addPlace({
    required String name,
    required PlaceTag tag,
    String url = '',
    String address = '',
    String memo = '',
  }) async {
    final place = Place(
      id: newId(),
      name: name,
      tag: tag,
      addedBy: _data.uid,
      createdAt: _now(),
      url: url,
      address: address,
      memo: memo,
      hearts: {_data.uid},
    );
    await _update((d) => d.copyWith(places: [...d.places, place]));
    return place;
  }

  Future<void> updatePlace(Place place) => _update(
    (d) => d.copyWith(
      places: [for (final p in d.places) p.id == place.id ? place : p],
    ),
  );

  Future<void> toggleHeart(String placeId) => _update((d) {
    return d.copyWith(
      places: [
        for (final p in d.places)
          if (p.id != placeId)
            p
          else
            p.copyWith(
              hearts: p.hearts.contains(d.uid)
                  ? ({...p.hearts}..remove(d.uid))
                  : {...p.hearts, d.uid},
            ),
      ],
    );
  });

  Future<void> deletePlace(String placeId) => _update(
    (d) => d.copyWith(
      places: [
        for (final p in d.places)
          if (p.id != placeId) p,
      ],
    ),
  );

  /// 06 日付を選ぶ / 07 カレンダー: 予定を足す。行きたい場所からなら、住所とメモを引き継ぐ。
  Future<Plan> addPlan({
    required String title,
    required DateTime date,
    Place? fromPlace,
    String memo = '',
  }) async {
    final plan = Plan(
      id: newId(),
      title: title,
      date: dateOnly(date),
      createdBy: _data.uid,
      placeId: fromPlace?.id,
      address: fromPlace?.address ?? '',
      memo: memo.isNotEmpty ? memo : (fromPlace?.memo ?? ''),
    );
    await _update((d) => d.copyWith(plans: [...d.plans, plan]));
    return plan;
  }

  Future<void> deletePlan(String planId) => _update(
    (d) => d.copyWith(
      plans: [
        for (final p in d.plans)
          if (p.id != planId) p,
      ],
    ),
  );

  /// 08 思い出にする: 写真はアプリのフォルダに写してから保存する。
  Future<Memory> addMemory({
    required String title,
    required DateTime date,
    Plan? fromPlan,
    String note = '',
    List<String> photoSources = const [],
  }) async {
    final id = newId();
    final photos = photoSources.isEmpty
        ? const <String>[]
        : await ref.read(photoStoreProvider).import(id, photoSources);
    final memory = Memory(
      id: id,
      title: title,
      date: dateOnly(date),
      createdBy: _data.uid,
      planId: fromPlan?.id,
      placeId: fromPlan?.placeId,
      note: note,
      photos: photos,
    );
    await _update((d) => d.copyWith(memories: [...d.memories, memory]));
    return memory;
  }

  Future<void> deleteMemory(String memoryId) async {
    await _update(
      (d) => d.copyWith(
        memories: [
          for (final m in d.memories)
            if (m.id != memoryId) m,
        ],
      ),
    );
    await ref.read(photoStoreProvider).deleteMemory(memoryId);
  }

  /// ペアを解除する。相手の承認は要らない (docs/service-design.md)。
  /// 解除したあとは、30 日たつまで自分の投稿を書き出せる。
  Future<void> unpair() => _update(
    (d) => d.copyWith(
      pair: d.pair!.unpair(by: d.uid, at: _now()),
    ),
  );

  /// 自分の投稿 (JSON と思い出の写真) を一時フォルダに書き出し、そのファイルのパスを返す。
  /// 先頭が JSON。共有シートに渡す。
  Future<List<String>> exportMyPosts() async {
    final now = _now();
    final export = buildOwnPostsExport(_data, now);
    final base = await ref.read(exportDirectoryProvider)();
    final dir = Directory(p.join(base.path, 'odekake-export'));
    // 前に書き出したものが残っていれば消す (今回の分だけを渡す)
    if (await dir.exists()) await dir.delete(recursive: true);
    await dir.create(recursive: true);

    final json = File(p.join(dir.path, exportJsonName));
    await json.writeAsString(
      const JsonEncoder.withIndent('  ').convert(export.json),
    );
    final paths = [json.path];
    final store = ref.read(photoStoreProvider);
    for (final MapEntry(key: name, value: rel) in export.photos.entries) {
      final src = store.resolve(rel);
      // 消えた写真があっても、ほかのものは書き出す
      if (!await src.exists()) continue;
      paths.add((await src.copy(p.join(dir.path, name))).path);
    }
    return paths;
  }

  /// ペア解除のあとで、端末のデータを消してペアリングからやり直す。
  Future<void> startOver() async {
    state = AsyncData(await _clear(_data.uid));
  }
}
