// アプリの状態と操作。画面はここを通して読み書きする。
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/account_service.dart';
import '../data/app_repository.dart';
import '../data/photo_key_store.dart';
import '../data/photo_store.dart';
import '../data/place_search.dart';
import '../domain/events.dart';
import '../domain/export.dart';
import '../domain/ids.dart';
import '../domain/models.dart';
import '../domain/photo_key.dart';
import '../domain/plan_import.dart';
import '../domain/special_days.dart';
import '../domain/retention.dart';

/// 保存先。main で上書きする (テストでは差し替える)。
final appRepositoryProvider = Provider<AppRepository>(
  (ref) => throw UnimplementedError('main で appRepositoryProvider を上書きする'),
);

/// 写真の置き場所。main で上書きする。
final photoStoreProvider = Provider<PhotoStore>(
  (ref) => throw UnimplementedError('main で photoStoreProvider を上書きする'),
);

/// 写真の鍵の置き場所。Firebase につないだ版は main で端末の安全な置き場所に替える。
final photoKeyStoreProvider = Provider<PhotoKeyStore>(
  (ref) => MemoryPhotoKeyStore(),
);

/// このペアの写真の鍵 (この端末になければ null)。鍵を入れたら読み直す。
final photoKeyProvider = FutureProvider.autoDispose.family<String?, String>(
  (ref, pairId) => ref.read(photoKeyStoreProvider).read(pairId),
);

/// いまの時刻。テストで日付を固定するために差し替える。
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// 書き出すファイルを一時的に置くフォルダ。共有シートに渡したら残しておく必要はないので一時フォルダにする。
/// テストでは差し替える。
final exportDirectoryProvider = Provider<Future<Directory> Function()>(
  (ref) => getTemporaryDirectory,
);

/// 自分の投稿を書き出した結果。
class const ExportResult({
  /// 書き出したファイル。先頭が JSON。
  required final List<String> paths,

  /// 取ってこられなかった (消えていた・通信できなかった) 写真の数。
  required final int missingPhotos,
});

final appControllerProvider = AsyncNotifierProvider<AppController, AppData>(
  AppController.new,
);

class AppController extends AsyncNotifier<AppData> {
  AppRepository get _repo => ref.read(appRepositoryProvider);
  DateTime _now() => ref.read(clockProvider)();

  /// 置き場所のデータの流れを聞き、変わるたびに (相手の変更も) 状態を置き換える。
  ///
  /// ペア解除から 30 日たっていたら、その端末のデータを消してペアリングの前に戻す
  /// (サーバーの分は Cloud Functions が消す)。起動したときは消し終わるまで待ってから画面を出す。
  @override
  Future<AppData> build() {
    // Firebase の版は、ログインしている人のデータを読む。ログインした・ログアウトした (アカウントを削除した) ら
    // signedInUidProvider が変わり、読み直す。00 ログインの画面を出しているあいだは読まない
    if (ref.watch(accountServiceProvider) != null &&
        ref.watch(signedInUidProvider).value == null) {
      return Completer<AppData>().future;
    }
    final first = Completer<AppData>();
    var purging = false;
    final sub = _repo.watch().listen(
      (data) async {
        final expired = _expired(data);
        if (expired != null && !purging) {
          purging = true;
          final leave = _leave(expired);
          if (!first.isCompleted) {
            try {
              await leave;
            } on Object catch (e, s) {
              if (!first.isCompleted) first.completeError(e, s);
              return;
            }
          } else {
            unawaited(leave);
          }
        }
        final shown = expired != null ? AppData(uid: data.uid) : data;
        if (first.isCompleted) {
          state = AsyncData(shown);
        } else {
          first.complete(shown);
        }
        // 加わったペアが届いたら、入れておいた誕生日を登録する
        final birthday = _pendingBirthday;
        final pair = shown.pair;
        if (birthday != null &&
            pair != null &&
            pair.members.contains(shown.uid)) {
          _pendingBirthday = null;
          unawaited(_addMyBirthday(pair.names[shown.uid] ?? '', birthday));
        }
        // 招待の合言葉に写真の鍵があれば、加わったペアの鍵としてこの端末に置く
        final photoKey = _pendingPhotoKey;
        if (photoKey != null &&
            pair != null &&
            pair.members.contains(shown.uid)) {
          _pendingPhotoKey = null;
          unawaited(
            ref
                .read(photoKeyStoreProvider)
                .write(pair.id, photoKey)
                .then((_) => ref.invalidate(photoKeyProvider(pair.id))),
          );
        }
        // 位置があって地域がない場所 (前に住所検索に失敗した・相手が保存した) の地域を出し直す
        unawaited(first.future.then((_) => _fillMissingAreas(shown.places)));
      },
      onError: (Object e, StackTrace s) {
        if (first.isCompleted) {
          state = AsyncError(e, s);
        } else {
          first.completeError(e, s);
        }
      },
    );
    ref.onDispose(sub.cancel);
    return first.future;
  }

  AppData get _data => state.requireValue;

  /// 解除から 30 日たったペア。なければ null。
  Pair? _expired(AppData data) => switch (data.pair) {
    final Pair pair && Pair(unpairedAt: final at?)
        when isDeletable(at, _now()) =>
      pair,
    _ => null,
  };

  /// この端末にあるペアの写真を消して、ペアから抜ける。
  Future<void> _leave(Pair pair) async {
    await ref.read(photoStoreProvider).deleteLocalCopies(pairId: pair.id);
    await ref.read(photoKeyStoreProvider).delete(pair.id);
    await _repo.leavePair();
  }

  /// 画面にすぐ出すために先に状態を変え ([local])、置き場所に書く ([write])。
  /// 書いた結果は watch() からも届き、そちらで置き換わる。
  Future<void> _update(
    AppData Function(AppData d) local,
    Future<void> Function(AppRepository repo) write,
  ) async {
    state = AsyncData(local(_data));
    await write(_repo);
  }

  /// 招待コードでの参加ができるか (サーバーにつないだ版だけ)。
  bool get canJoinByCode => _repo.canJoinByCode;

  /// 01 ペアリング: 自分だけのペアを作る (相手は招待コードで加わる)。
  /// 自分の誕生日を、はじめに記念日として登録する。付き合った日は、はじめは入れない (設定であとから入れる)。
  Future<void> createPair({
    required String myName,
    DateTime? birthday,
    DateTime? startedOn,
  }) async {
    final pair = Pair(
      id: newId(),
      members: [_data.uid],
      names: {_data.uid: myName},
      startedOn: startedOn == null ? null : dateOnly(startedOn),
      inviteCode: newInviteCode(),
      inviteIssuedAt: DateTime.now(),
    );
    // 写真の鍵は、ペアを作る人の端末で作る。相手には招待のメッセージで渡す (サーバーには渡さない)
    await ref.read(photoKeyStoreProvider).write(pair.id, newPhotoKey());
    await _update(
      (d) => d.copyWith(pair: pair),
      (repo) => repo.createPair(pair),
    );
    // 誕生日はなくてもよい (2026-12-16。あとからホームのすすめ・設定で登録できる)
    if (birthday != null) await _addMyBirthday(myName, birthday);
  }

  Future<void> _addMyBirthday(String name, DateTime birthday) => _addSpecialDay(
    SpecialDay(
      id: newId(),
      kind: SpecialDayKind.birthday,
      title: name,
      date: dateOnly(birthday),
      createdBy: _data.uid,
      createdAt: _now(),
      updatedAt: _now(),
    ),
  );

  /// 招待コードで加わるときに入れた誕生日。加わったペアが届いたら、記念日に登録する。
  DateTime? _pendingBirthday;

  /// 招待の合言葉に入っていた写真の鍵。加わったペアが届いたら、この端末に置く。
  String? _pendingPhotoKey;

  /// 招待コードを発行し直す (期限が切れた・人に見られたとき)。相手が加わる前だけ。
  Future<void> reissueInviteCode() {
    final oldCode = _data.pair!.inviteCode;
    final newCode = newInviteCode();
    final now = DateTime.now();
    return _update(
      (d) => d.copyWith(
        pair: d.pair!.copyWith(inviteCode: newCode, inviteIssuedAt: now),
      ),
      (repo) => repo.reissueInviteCode(oldCode: oldCode, newCode: newCode),
    );
  }

  /// 01 ペアリング: 相手から届いた招待の合言葉 (招待コード + 写真の鍵) で、相手のペアに加わる。
  /// 招待コードだけでも加われる (そのときは写真の鍵を、あとで設定から入れる)。
  /// 失敗したら PairJoinException (理由は画面に出す)。加わったペアは watch() から届く。
  Future<void> joinPair({
    required String code,
    required String myName,
    DateTime? birthday,
  }) async {
    final token = parseInviteToken(code);
    if (token == null) {
      throw const PairJoinException(PairJoinError.notFound);
    }
    _pendingBirthday = birthday;
    _pendingPhotoKey = token.key;
    try {
      // サーバーに送るのは招待コードだけ。写真の鍵は送らない
      await _repo.joinPair(code: token.code, myName: myName);
    } on Object {
      _pendingBirthday = null;
      _pendingPhotoKey = null;
      rethrow;
    }
  }

  /// 設定から写真の鍵を入れる (機種変更のあと・招待コードだけで加わったとき)。
  /// 形が違えば false。入れたら、写真を開き直せる。
  Future<bool> setPhotoKey(String input) async {
    final pair = _data.pair;
    final key = normalizePhotoKey(input);
    if (pair == null || !isPhotoKey(key)) return false;
    await ref.read(photoKeyStoreProvider).write(pair.id, key);
    ref.invalidate(photoKeyProvider(pair.id));
    // 鍵がなくて上げられなかった自分の写真を、いま上げる
    unawaited(ref.read(photoStoreProvider).retryUploads());
    return true;
  }

  Future<void> updatePair({String? myName, DateTime? startedOn}) async {
    final day = startedOn == null ? null : dateOnly(startedOn);
    await _update((d) {
      final pair = d.pair!;
      return d.copyWith(
        pair: pair.copyWith(
          names: myName == null ? null : {...pair.names, d.uid: myName},
          startedOn: day,
        ),
      );
    }, (repo) => repo.updatePair(myName: myName, startedOn: day));
    // 誕生日に出す名前も、新しい呼び名にそろえる
    final mine = myName == null
        ? null
        : birthdayOf(_data.specialDays, _data.uid);
    if (mine != null && mine.title != myName) {
      await _updateSpecialDay(mine.copyWith(title: myName));
    }
  }

  /// 自分の誕生日を登録する (登録してあれば日付を直す)。名前はいまの呼び名にする。
  Future<void> setMyBirthday(DateTime date) async {
    final mine = birthdayOf(_data.specialDays, _data.uid);
    final name = _data.pair?.names[_data.uid] ?? '';
    if (mine == null) {
      await _addMyBirthday(name, date);
      return;
    }
    await _updateSpecialDay(
      mine.copyWith(
        title: name.isEmpty ? mine.title : name,
        date: dateOnly(date),
      ),
    );
  }

  /// 03 保存シート: 行きたい場所を足す。保存した人のハートを付けておく。
  Future<Place> addPlace({
    String? id,
    required String name,
    PlaceTag? tag,
    String url = '',
    String address = '',
    PlaceLocation? location,
  }) async {
    final now = _now();
    final place = Place(
      id: id ?? newId(),
      name: name,
      tag: tag,
      addedBy: _data.uid,
      createdAt: now,
      updatedAt: now,
      url: url,
      address: address,
      location: location,
    );
    await _update(
      (d) => d.copyWith(places: [...d.places, place]),
      (repo) => repo.addPlace(place),
    );
    // 住所検索を待たずに保存し、地域は出せたら直す
    unawaited(_fillArea(place));
    return place;
  }

  /// イベントを行きたい場所に入れる (docs/DESIGN.md「イベント」)。もう入れてあれば、それを返す (2 回入れない)。
  /// 地域は一覧の都道府県と会場の市区町村なので、住所検索はしない。
  Future<Place> addPlaceFromEvent(
    EventItem event, {
    required String regionName,
  }) async {
    final saved = _data.places.where((p) => p.eventId == event.id).firstOrNull;
    if (saved != null) return saved;
    final place = placeFromEvent(
      event,
      regionName: regionName,
      id: newId(),
      addedBy: _data.uid,
      now: _now(),
    );
    await _update(
      (d) => d.copyWith(places: [...d.places, place]),
      (repo) => repo.addPlace(place),
    );
    return place;
  }

  Future<void> updatePlace(Place place) async {
    final before = _data.placeById(place.id);
    // 位置を消したら地域も消す。位置を変えたら、前の位置の地域は捨てて出し直す
    final moved = place.location == null || place.location != before?.location;
    final next = (moved ? place.copyWith(clearArea: true) : place).copyWith(
      updatedAt: _now(),
    );
    await _update(
      (d) => d.copyWith(
        places: [for (final p in d.places) p.id == next.id ? next : p],
      ),
      (repo) => repo.updatePlace(next),
    );
    unawaited(_fillArea(next));
  }

  /// 地域を出し終えた (または出そうとした) 位置。同じ場所の同じ位置では、1 回の起動で 1 度しか住所検索しない。
  final _areaTried = <String>{};

  Future<void> _fillMissingAreas(List<Place> places) async {
    for (final place in places) {
      await _fillArea(place);
    }
  }

  /// 位置があって地域がない [place] に、地域を入れる。出せなければそのまま。
  Future<void> _fillArea(Place place) async {
    final at = place.location;
    if (at == null || place.area != null) return;
    if (!_areaTried.add('${place.id}:${at.lat},${at.lng}')) return;
    PlaceArea? area;
    try {
      area = await ref.read(placeAreaLookupProvider)(at, const Locale('ja'));
    } on Object {
      return;
    }
    if (area == null || !state.hasValue) return;
    // 調べているあいだに、場所が消された・位置が変わった・地域が入ったときは何もしない
    final now = _data.placeById(place.id);
    if (now == null || now.location != at || now.area != null) return;
    final next = now.copyWith(area: area, updatedAt: _now());
    try {
      await _update(
        (d) => d.copyWith(
          places: [for (final p in d.places) p.id == next.id ? next : p],
        ),
        (repo) => repo.updatePlace(next),
      );
    } on Object {
      // 書けなかったら、地域なしのまま (次の起動でもう一度出す)
    }
  }

  Future<void> deletePlace(String placeId) => _update(
    (d) => d.copyWith(places: [...d.places.where((p) => p.id != placeId)]),
    (repo) => repo.deletePlace(placeId),
  );

  /// 06 日付を選ぶ / 07 カレンダー: 予定を足す。行きたい場所からなら、住所を引き継ぐ。
  /// [personal] なら自分の個人の予定にする (行きたい場所は付けない)。
  Future<Plan> addPlan({
    required String title,
    required DateTime date,
    DateTime? endDate,
    Place? fromPlace,
    List<Place>? places,
    String? startTime,
    bool personal = false,
    String memo = '',
  }) async {
    final chosen = personal ? const <Place>[] : places ?? [?fromPlace];
    final now = _now();
    final plan = Plan(
      id: newId(),
      title: title,
      date: dateOnly(date),
      endDate: dateOnly(endDate ?? date),
      startTime: startTime,
      createdBy: _data.uid,
      createdAt: now,
      updatedAt: now,
      placeIds: [for (final p in chosen) p.id],
      address: chosen.firstOrNull?.address ?? '',
      owner: personal ? _data.uid : null,
      memo: memo.trim(),
    );
    await _update(
      (d) => d.copyWith(plans: [...d.plans, plan]),
      (repo) => repo.addPlan(plan),
    );
    return plan;
  }

  /// 07 予定の取り込み: ほかのカレンダーの予定を、まとめて予定にする。場所の欄は住所に入れる (行きたい場所には結び付けない)。
  /// 相手への通知は、サーバーで 30 分ごとに 1 つにまとめる (functions の notifyPlanAdded)。
  Future<List<Plan>> importPlans(List<ExternalEvent> events) async {
    if (events.isEmpty) return const [];
    final now = _now();
    final plans = [
      for (final e in events)
        Plan(
          id: newId(),
          title: e.title,
          date: e.date,
          endDate: e.lastDay,
          startTime: e.startTime,
          createdBy: _data.uid,
          createdAt: now,
          updatedAt: now,
          address: e.location,
        ),
    ];
    await _update((d) => d.copyWith(plans: [...d.plans, ...plans]), (
      repo,
    ) async {
      for (final p in plans) {
        await repo.addPlan(p);
      }
    });
    return plans;
  }

  /// 07 予定の同期: 元のカレンダーに合わせて、予定を足す・直す・消す。足した予定を [adds] と同じ順で返す。
  /// [updates] は元で変わった項目を上書きした予定 ([mergeSyncedChanges])。直した時刻だけをここで付ける。
  Future<List<Plan>> applyPlanSync({
    required List<ExternalEvent> adds,
    required List<Plan> updates,
    required List<String> deletes,
  }) async {
    final now = _now();
    final added = [
      for (final e in adds)
        Plan(
          id: newId(),
          title: e.title,
          date: e.date,
          endDate: e.lastDay,
          startTime: e.startTime,
          createdBy: _data.uid,
          createdAt: now,
          updatedAt: now,
          address: e.location,
        ),
    ];
    final updated = {
      for (final p in updates)
        p.id: Plan(
          id: p.id,
          title: p.title,
          date: p.date,
          endDate: p.lastDay,
          startTime: p.startTime,
          createdBy: p.createdBy,
          createdAt: p.createdAt,
          updatedAt: now,
          placeIds: p.placeIds,
          address: p.address,
          skipped: p.skipped,
          owner: p.owner,
          memo: p.memo,
        ),
    };
    final gone = deletes.toSet();
    await _update(
      (d) => d.copyWith(
        plans: [
          for (final p in d.plans)
            if (!gone.contains(p.id)) updated[p.id] ?? p,
          ...added,
        ],
      ),
      (repo) async {
        for (final p in added) {
          await repo.addPlan(p);
        }
        for (final p in updated.values) {
          await repo.updatePlan(p);
        }
        for (final id in gone) {
          await repo.deletePlan(id);
        }
      },
    );
    return added;
  }

  /// 予定の編集・カレンダーの追加: 名前・日・行きたい場所を変える。
  /// 最初の行きたい場所を選び直したら、住所はその場所のものにする。
  /// [personal] を渡したら、ふたりの予定と自分の個人の予定を切り替える (個人の予定は行きたい場所を外す)。
  /// [memo] を渡したらメモを替える (空なら消す)。渡さなければそのまま。
  Future<void> updatePlan(
    Plan plan, {
    required String title,
    required DateTime date,
    DateTime? endDate,
    List<Place> places = const [],
    String? startTime,
    bool? personal,
    String? memo,
  }) {
    final owner = switch (personal) {
      null => plan.owner,
      true => _data.uid,
      false => null,
    };
    if (owner != null) places = const [];
    final place = places.firstOrNull;
    final placeChanged = place?.id != plan.firstPlaceId;
    final next = Plan(
      id: plan.id,
      title: title,
      date: dateOnly(date),
      endDate: dateOnly(endDate ?? date),
      startTime: startTime,
      createdBy: plan.createdBy,
      createdAt: plan.createdAt,
      updatedAt: _now(),
      placeIds: [for (final p in places) p.id],
      // 個人の予定にしたときは、行きたい場所を外しても住所は残す
      address: placeChanged && owner == null
          ? (place?.address ?? '')
          : plan.address,
      skipped: plan.skipped,
      owner: owner,
      memo: memo?.trim() ?? plan.memo,
    );
    return _update(
      (d) => d.copyWith(
        plans: [for (final p in d.plans) p.id == plan.id ? next : p],
      ),
      (repo) => repo.updatePlan(next),
    );
  }

  /// 予定を「行かなかった」にする (取り消すなら false)。ふたりの端末に同じく出る。
  Future<void> setPlanSkipped(String planId, {bool skipped = true}) => _update(
    (d) => d.copyWith(
      plans: [
        for (final p in d.plans) p.id == planId ? p.withSkipped(skipped) : p,
      ],
    ),
    (repo) => repo.setPlanSkipped(planId, skipped),
  );

  Future<void> deletePlan(String planId) => _update(
    (d) => d.copyWith(plans: [...d.plans.where((p) => p.id != planId)]),
    (repo) => repo.deletePlan(planId),
  );

  /// 好きな名前の記念日を足す (設定の「記念日を追加」)。毎年くり返す。
  Future<SpecialDay> addAnniversary({
    required String title,
    required DateTime date,
  }) async {
    final now = _now();
    final day = SpecialDay(
      id: newId(),
      kind: SpecialDayKind.other,
      title: title,
      date: dateOnly(date),
      createdBy: _data.uid,
      createdAt: now,
      updatedAt: now,
    );
    await _addSpecialDay(day);
    return day;
  }

  /// 記念日の名前と日付を直す。
  Future<void> updateAnniversary(
    SpecialDay day, {
    required String title,
    required DateTime date,
  }) => _updateSpecialDay(day.copyWith(title: title, date: dateOnly(date)));

  Future<void> deleteSpecialDay(String dayId) => _update(
    (d) =>
        d.copyWith(specialDays: [...d.specialDays.where((s) => s.id != dayId)]),
    (repo) => repo.deleteSpecialDay(dayId),
  );

  Future<void> _addSpecialDay(SpecialDay day) => _update(
    (d) => d.copyWith(specialDays: [...d.specialDays, day]),
    (repo) => repo.addSpecialDay(day),
  );

  Future<void> _updateSpecialDay(SpecialDay day) {
    final next = day.copyWith(updatedAt: _now());
    return _update(
      (d) => d.copyWith(
        specialDays: [
          for (final s in d.specialDays) s.id == next.id ? next : s,
        ],
      ),
      (repo) => repo.updateSpecialDay(next),
    );
  }

  /// 08 思い出にする: 写真はアプリのフォルダに写してから保存する (つないだ版は Storage にも上げる)。
  Future<Memory> addMemory({
    required String title,
    required DateTime date,
    DateTime? endDate,
    Plan? fromPlan,
    List<String> placeIds = const [],
    List<String> photoSources = const [],
  }) async {
    final id = newId();
    final photos = photoSources.isEmpty
        ? const <String>[]
        : await ref
              .read(photoStoreProvider)
              .import(
                pairId: _data.pair!.id,
                memoryId: id,
                sources: photoSources,
              );
    final now = _now();
    final memory = Memory(
      id: id,
      title: title,
      date: dateOnly(date),
      endDate: dateOnly(endDate ?? date),
      createdBy: _data.uid,
      createdAt: now,
      updatedAt: now,
      planId: fromPlan?.id,
      // 画面が予定の場所を初めから入れる。全部外したら、外したまま (行かなかった)
      placeIds: placeIds,
      photos: photos,
    );
    await _update(
      (d) => d.copyWith(memories: [...d.memories, memory]),
      (repo) => repo.addMemory(memory),
    );
    return memory;
  }

  /// 思い出の編集: 名前・日・行った場所を変える。
  /// 写真は、残すもの [keepPhotos] (null なら今のまま全部) と、足すもの [addPhotoSources] で決める。
  /// 外した写真は手元から消す (Storage のものは、変更がサーバーに届いたあとで Cloud Functions が消す)。
  /// 思い出に写真を足す (一覧からのワンタップ)。ほかの項目は変えない。
  /// [onLocal] は、写真が手元の思い出に並んだとき (サーバーに届くのを待つ前) に呼ぶ。
  Future<void> addMemoryPhotos(
    Memory memory,
    List<String> sources, {
    VoidCallback? onLocal,
  }) => updateMemory(
    memory,
    title: memory.title,
    date: memory.date,
    placeIds: memory.placeIds,
    addPhotoSources: sources,
    photosOnly: true,
    onLocal: onLocal,
  );

  /// 思い出の写真を 1 枚消す (大きく見る画面から)。ほかの項目と写真は変えない。
  Future<void> removeMemoryPhoto(Memory memory, String photo) =>
      removeMemoryPhotos(memory, {photo});

  /// 思い出の写真を何枚か消す (詳細で選んで)。ほかの項目と写真は変えない。
  Future<void> removeMemoryPhotos(Memory memory, Set<String> photos) =>
      updateMemory(
        memory,
        title: memory.title,
        date: memory.date,
        placeIds: memory.placeIds,
        keepPhotos: [
          for (final p in memory.photos)
            if (!photos.contains(p)) p,
        ],
        photosOnly: true,
      );

  Future<void> updateMemory(
    Memory memory, {
    required String title,
    required DateTime date,
    DateTime? endDate,
    required List<String> placeIds,
    List<String>? keepPhotos,
    List<String> addPhotoSources = const [],
    bool photosOnly = false,
    VoidCallback? onLocal,
  }) async {
    final keep = keepPhotos ?? memory.photos;
    final removed = [
      for (final p in memory.photos)
        if (!keep.contains(p)) p,
    ];
    final added = addPhotoSources.isEmpty
        ? const <String>[]
        : await ref
              .read(photoStoreProvider)
              .import(
                pairId: _data.pair!.id,
                memoryId: memory.id,
                sources: addPhotoSources,
              );
    final next = Memory(
      id: memory.id,
      title: title,
      date: dateOnly(date),
      // 渡さなければ、日を動かした分だけ最後の日も動かす (日数はそのまま)
      endDate: dateOnly(
        endDate ??
            DateTime(date.year, date.month, date.day + memory.dayCount - 1),
      ),
      createdBy: memory.createdBy,
      createdAt: memory.createdAt,
      updatedAt: _now(),
      planId: memory.planId,
      placeIds: placeIds,
      photos: [...keep, ...added],
    );
    // 写真だけのときは、手元の今の思い出 (相手が直した名前など) に写真の増減だけを当てる
    Memory apply(Memory m) => photosOnly
        ? m.withPhotos([
            for (final p in m.photos)
              if (!removed.contains(p)) p,
            ...added,
          ], updatedAt: next.updatedAt)
        : next;
    // (_update は手元の値をすぐ変えてから、サーバーへの書き込みを待つ)
    final write = _update(
      (d) => d.copyWith(
        memories: [
          for (final m in d.memories) m.id == memory.id ? apply(m) : m,
        ],
      ),
      (repo) => repo.updateMemory(
        next,
        addedPhotos: added,
        removedPhotos: removed,
        photosOnly: photosOnly,
      ),
    );
    onLocal?.call();
    await write;
    if (removed.isNotEmpty) {
      await ref
          .read(photoStoreProvider)
          .deletePhotos(
            pairId: _data.pair!.id,
            memoryId: memory.id,
            photos: removed,
          );
    }
  }

  Future<void> deleteMemory(String memoryId) async {
    final memory = _data.memoryById(memoryId);
    await _update(
      (d) =>
          d.copyWith(memories: [...d.memories.where((m) => m.id != memoryId)]),
      (repo) => repo.deleteMemory(memoryId),
    );
    await ref
        .read(photoStoreProvider)
        .deleteMemory(
          pairId: _data.pair!.id,
          memoryId: memoryId,
          photos: memory?.photos ?? const [],
        );
  }

  /// ペアを解除する。相手の承認は要らない (docs/PRODUCT.md)。
  /// 解除したあとは、30 日たつまで自分の投稿を書き出せる。相手の画面にも watch() から届く。
  Future<void> unpair() {
    final at = _now();
    return _update(
      (d) => d.copyWith(
        pair: d.pair!.unpair(by: d.uid, at: at),
      ),
      (repo) => repo.unpair(at: at),
    );
  }

  /// 今日の質問に答える。答えは書き直せない (docs/DESIGN.md「今日の質問」)。
  Future<void> answerQuestion(String questionId, String text) {
    final answer = Answer(
      questionId: questionId,
      uid: _data.uid,
      text: text,
      answeredAt: _now(),
    );
    return _update(
      (d) => d.copyWith(
        answers: [...d.answers, answer],
        questionProgress: {
          ...d.questionProgress,
          questionId: {
            ...?d.questionProgress[questionId],
            d.uid: dateOnly(answer.answeredAt),
          },
        },
      ),
      (repo) => repo.answerQuestion(answer),
    );
  }

  /// 自分の投稿 (JSON と思い出の写真) を一時フォルダに書き出す。共有シートに渡す。
  /// 写真が手元になければ取ってくる (つないだ版で相手の端末から移ったときなど)。
  /// [questionText] は今日の質問の文 (端末の言語のもの)。書き出す答えに添える。
  Future<ExportResult> exportMyPosts({
    String Function(String questionId)? questionText,
  }) async {
    final export = buildOwnPostsExport(
      _data,
      _now(),
      questionText: questionText,
    );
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
    var missing = 0;
    final store = ref.read(photoStoreProvider);
    for (final MapEntry(key: name, value: path) in export.photos.entries) {
      // 取ってこられない写真があっても、ほかのものは書き出す
      try {
        final src = await store.open(path);
        paths.add((await src.copy(p.join(dir.path, name))).path);
      } on Object {
        missing++;
      }
    }
    return ExportResult(paths: paths, missingPhotos: missing);
  }

  /// ペア解除のあとで、端末のデータと写真を消してペアリングからやり直す。
  /// アカウントを削除する (docs/DESIGN.md「アカウントの削除」)。サーバーの片づけは [AccountService.deleteAccount]。
  /// 消せたら、この端末に置いたペアの写真も消す。ログアウトするので、00 ログインの画面に戻る
  /// (ログインし直すと [signedInUidProvider] が変わり、読み直す)。
  /// アプリロック・通知・端末のカレンダーの設定は端末ごとのものなので残す。
  Future<DeleteOutcome> deleteAccount(AccountService account) async {
    final pairId = _data.pair?.id;
    final outcome = await account.deleteAccount();
    if (outcome != DeleteOutcome.deleted) return outcome;
    if (pairId != null) {
      try {
        await ref.read(photoStoreProvider).deleteLocalCopies(pairId: pairId);
      } on Object catch (e) {
        debugPrint('delete local photos: $e');
      }
    }
    return outcome;
  }

  Future<void> startOver() async {
    final pair = _data.pair;
    if (pair == null) return;
    state = AsyncData(AppData(uid: _data.uid));
    await _leave(pair);
  }
}
