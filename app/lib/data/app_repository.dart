// データの読み書き。
// Firebase につないでいない版は端末の中 (SharedPreferences) に保存する (LocalAppRepository)。
// つないだ版は Firestore に保存し、相手の変更もリアルタイムで届く (FirestoreAppRepository)。どちらを使うかは main で決める。
import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/ids.dart';
import '../domain/models.dart';

/// アプリのデータの置き場所。
///
/// 書き込みは 1 件ずつ (相手と同時に書いても、互いの変更を消し合わないように)。
/// 書いた結果と相手の変更は [watch] に流れる。
abstract interface class AppRepository {
  /// データ全体の流れ。最初の値はいま保存されているもの。そのあとは変わるたびに流れる。
  Stream<AppData> watch();

  /// 招待コードでの参加 ([joinPair]) ができるか。サーバーにつないでいない版ではできない。
  bool get canJoinByCode;

  /// サーバーに届くか (画面を引っ張って更新したとき、届かなければ知らせる)。
  /// サーバーにつないでいない版は、いつも true。
  Future<bool> reachServer();

  /// 自分だけが入ったペアを作る。
  Future<void> createPair(Pair pair);

  /// 自分の呼び名・付き合った日を変える。null のものは変えない。
  Future<void> updatePair({String? myName, DateTime? startedOn});

  /// 招待コードを [oldCode] から [newCode] に発行し直す (相手が加わる前だけ)。古いコードは使えなくなる。
  Future<void> reissueInviteCode({
    required String oldCode,
    required String newCode,
  });

  /// 招待コードで相手のペアに加わる。失敗したら [PairJoinException]。
  Future<void> joinPair({required String code, required String myName});

  Future<void> addPlace(Place place);

  /// 行きたい場所の中身 (名前・タグ・URL・位置) を書き換える。
  Future<void> updatePlace(Place place);

  Future<void> deletePlace(String placeId);

  Future<void> addPlan(Plan plan);

  /// 予定の名前・日・行きたい場所・住所を書き換える。
  Future<void> updatePlan(Plan plan);

  /// 予定の「行かなかった」だけを書く (ほかの項目は変えない)。
  Future<void> setPlanSkipped(String planId, bool skipped);

  Future<void> deletePlan(String planId);

  /// 付き合った日のほかの記念日 (誕生日など) を足す。
  Future<void> addSpecialDay(SpecialDay day);

  /// 記念日の種類・名前・日付・毎年かどうかを書き換える。作った人と作った時刻は変えない。
  Future<void> updateSpecialDay(SpecialDay day);

  Future<void> deleteSpecialDay(String dayId);

  Future<void> addMemory(Memory memory);

  /// 思い出の名前・日・行った場所を書き換え、写真を [addedPhotos] だけ足して [removedPhotos] だけ外す。
  /// 写真は並び全体を書き直さない (ふたりが同時に足し外ししても、相手の分を消さないように)。作った人は変えない。
  /// [photosOnly] なら名前・日・行った場所は書かない (写真を足す・消すだけのとき。相手が同じころに直した
  /// 名前を、手元の古い名前で戻さないように)。
  Future<void> updateMemory(
    Memory memory, {
    List<String> addedPhotos = const [],
    List<String> removedPhotos = const [],
    bool photosOnly = false,
  });

  Future<void> deleteMemory(String memoryId);

  /// 自分の側からペアを解除する (相手の承認は要らない)。解除した時刻と人をペアに書く。
  /// [at] は端末の時刻。サーバーにつないだ版は、時刻をずらせないようサーバーの時刻を書く。
  Future<void> unpair({required DateTime at});

  /// 解除したペアから抜けて、ペアリングの前に戻る (はじめからやり直す・解除から 30 日たった)。
  /// ペアのデータそのものは消さない (サーバーの分は解除から 30 日後に Cloud Functions が消す)。
  Future<void> leavePair();

  /// 自分の「予定あり」の日 (端末カレンダーから作ったもの) を置き換える。null なら消す (読み取りをオフにした)。
  /// 相手の分には触らない。
  Future<void> setBusyDays(Set<DateTime>? days);

  /// 今日の質問に答える。答えと「だれがいつ答えたか」をいっしょに書く。答えは書き直せない。
  Future<void> answerQuestion(Answer answer);
}

/// 招待コードで参加できなかった理由。画面に出す文は ui/labels.dart で端末の言語に合わせて作る。
enum PairJoinError {
  /// サーバーにつないでいない版。
  serverRequired,

  /// コードの形が違う・見つからない。
  notFound,

  /// コードの有効期限が切れている (発行から 24 時間)。
  expired,

  /// 相手のペアがもう 2 人そろっている。
  pairFull,

  /// 自分がもう別のペアに入っている。
  alreadyPaired,

  /// 通信できない・サーバーの不具合。
  unavailable,

  /// コードを何度も間違えたので、しばらく参加できない (総当たりを防ぐ回数の上限。docs/security.md)。
  tooManyAttempts,
}

class const PairJoinException(final PairJoinError error) implements Exception {
  @override
  String toString() => 'PairJoinException(${error.name})';
}

/// データ全体を 1 つにまとめて端末に保存する置き場所の共通部分。
/// 1 件ずつの書き込みを、全体を読み替えて保存することで行う。
abstract class WholeAppRepository implements AppRepository {
  /// 保存したデータ。初めての起動なら null。
  Future<AppData?> load();

  Future<void> save(AppData data);

  AppData? _data;

  /// 書いたものを書いた順に、その場で流す (あとから古い値が届いて、画面の状態を巻き戻さないように)。
  final _changes = StreamController<AppData>.broadcast(sync: true);

  Future<AppData> _current() async {
    final loaded = _data ?? await load();
    if (loaded != null) return _data = loaded;
    // 初めての起動。この端末の利用者の uid を作って保存する
    final fresh = AppData(uid: newId());
    await save(fresh);
    return _data = fresh;
  }

  @override
  Stream<AppData> watch() {
    StreamSubscription<AppData>? sub;
    late final StreamController<AppData> out;
    out = StreamController<AppData>(
      sync: true,
      onListen: () async {
        sub = _changes.stream.listen(out.add);
        try {
          out.add(await _current());
        } on Object catch (e, s) {
          out.addError(e, s);
        }
      },
      onCancel: () => sub?.cancel(),
    );
    return out.stream;
  }

  Future<void> _mutate(AppData Function(AppData d) f) async {
    final next = f(await _current());
    _data = next;
    await save(next);
    _changes.add(next);
  }

  @override
  bool get canJoinByCode => false;

  @override
  Future<bool> reachServer() async => true;

  @override
  Future<void> joinPair({required String code, required String myName}) =>
      Future.error(const PairJoinException(PairJoinError.serverRequired));

  @override
  Future<void> createPair(Pair pair) => _mutate((d) => d.copyWith(pair: pair));

  @override
  Future<void> reissueInviteCode({
    required String oldCode,
    required String newCode,
  }) => _mutate(
    (d) => d.copyWith(
      pair: d.pair!.copyWith(
        inviteCode: newCode,
        inviteIssuedAt: DateTime.now(),
      ),
    ),
  );

  @override
  Future<void> updatePair({String? myName, DateTime? startedOn}) =>
      _mutate((d) {
        final pair = d.pair!;
        return d.copyWith(
          pair: pair.copyWith(
            names: myName == null ? null : {...pair.names, d.uid: myName},
            startedOn: startedOn,
          ),
        );
      });

  @override
  Future<void> addPlace(Place place) =>
      _mutate((d) => d.copyWith(places: [...d.places, place]));

  @override
  Future<void> updatePlace(Place place) => _mutate(
    (d) => d.copyWith(
      places: [for (final p in d.places) p.id == place.id ? place : p],
    ),
  );

  @override
  Future<void> deletePlace(String placeId) => _mutate(
    (d) => d.copyWith(places: [...d.places.where((p) => p.id != placeId)]),
  );

  @override
  Future<void> addPlan(Plan plan) =>
      _mutate((d) => d.copyWith(plans: [...d.plans, plan]));

  @override
  Future<void> setPlanSkipped(String planId, bool skipped) => _mutate(
    (d) => d.copyWith(
      plans: [
        for (final p in d.plans) p.id == planId ? p.withSkipped(skipped) : p,
      ],
    ),
  );

  @override
  Future<void> updatePlan(Plan plan) => _mutate(
    (d) => d.copyWith(
      plans: [for (final p in d.plans) p.id == plan.id ? plan : p],
    ),
  );

  @override
  Future<void> deletePlan(String planId) => _mutate(
    (d) => d.copyWith(plans: [...d.plans.where((p) => p.id != planId)]),
  );

  @override
  Future<void> addSpecialDay(SpecialDay day) =>
      _mutate((d) => d.copyWith(specialDays: [...d.specialDays, day]));

  @override
  Future<void> updateSpecialDay(SpecialDay day) => _mutate(
    (d) => d.copyWith(
      specialDays: [for (final s in d.specialDays) s.id == day.id ? day : s],
    ),
  );

  @override
  Future<void> deleteSpecialDay(String dayId) => _mutate(
    (d) =>
        d.copyWith(specialDays: [...d.specialDays.where((s) => s.id != dayId)]),
  );

  @override
  Future<void> addMemory(Memory memory) =>
      _mutate((d) => d.copyWith(memories: [...d.memories, memory]));

  /// 端末だけの版は、ひとりで書くので、写真も [memory] の並びをそのまま書く。
  @override
  Future<void> updateMemory(
    Memory memory, {
    List<String> addedPhotos = const [],
    List<String> removedPhotos = const [],
    bool photosOnly = false,
  }) => _mutate(
    (d) => d.copyWith(
      memories: [
        for (final m in d.memories)
          if (m.id != memory.id)
            m
          else if (photosOnly)
            m.withPhotos([
              for (final p in m.photos)
                if (!removedPhotos.contains(p)) p,
              ...addedPhotos.where((p) => !m.photos.contains(p)),
            ], updatedAt: memory.updatedAt)
          else
            memory,
      ],
    ),
  );

  @override
  Future<void> deleteMemory(String memoryId) => _mutate(
    (d) => d.copyWith(memories: [...d.memories.where((m) => m.id != memoryId)]),
  );

  @override
  Future<void> unpair({required DateTime at}) => _mutate(
    (d) => d.copyWith(
      pair: d.pair!.unpair(by: d.uid, at: at),
    ),
  );

  /// 端末の中のデータは、この端末にしかないので、ここで行きたい場所・予定・思い出ごと消す。uid は残す。
  @override
  Future<void> leavePair() => _mutate((d) => AppData(uid: d.uid));

  @override
  Future<void> setBusyDays(Set<DateTime>? days) => _mutate(
    (d) => d.copyWith(
      busy: {
        for (final e in d.busy.entries)
          if (e.key != d.uid) e.key: e.value,
        d.uid: ?days,
      },
    ),
  );

  @override
  Future<void> answerQuestion(Answer answer) => _mutate(
    (d) => d.copyWith(
      answers: [
        ...d.answers.where(
          (a) => a.questionId != answer.questionId || a.uid != answer.uid,
        ),
        answer,
      ],
      questionProgress: {
        ...d.questionProgress,
        answer.questionId: {
          ...?d.questionProgress[answer.questionId],
          answer.uid: dateOnly(answer.answeredAt),
        },
      },
    ),
  );
}

class LocalAppRepository(final SharedPreferences _prefs)
    extends WholeAppRepository {
  /// 保存のキー。変えると前のデータが読めなくなる (pr-review 2.2)。
  static const key = 'app.v1';

  /// 読めなかった元の文字列の退避先 (消さずに残し、あとで直せるようにする)。
  static const brokenKey = 'app.v1.broken';

  @override
  Future<AppData?> load() async {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    try {
      return AppData.fromJson(jsonDecode(raw) as Map<String, Object?>);
    } on Object {
      await _prefs.setString(brokenKey, raw);
      rethrow;
    }
  }

  @override
  Future<void> save(AppData data) async {
    await _prefs.setString(key, jsonEncode(data.toJson()));
  }
}
