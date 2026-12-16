// Firestore に保存する置き場所。ペアの 2 人で同じデータを見て、相手の変更もリアルタイムで届く。
//
// 文書の置き場所 (firebase/firestore.rules と合わせる):
//   users/{uid}                     { pairId }                     本人だけ
//   pairs/{pairId}                  Pair.toJson() から id を除いたもの   ペアの 2 人だけ
//   pairs/{pairId}/places/{id}      Place.toJson() から id を除いたもの
//   pairs/{pairId}/plans/{id}       Plan.toJson() から id を除いたもの
//   pairs/{pairId}/memories/{id}    Memory.toJson() から id を除いたもの (photos は Storage のパス)
//   pairs/{pairId}/busy/{uid}       { days, updatedAt }            「予定あり」の日。本人だけが書ける
//   pairs/{pairId}/answers/{questionId}_{uid}  Answer.toJson()      今日の質問の答え。書き直せない。
//                                   相手の答えは、自分が同じ質問に答えたあとだけ読める
//   pairs/{pairId}/questions/{questionId}  { answeredOn: { uid: 'yyyy-MM-dd' } }  だれがいつ答えたか (中身は入れない)
//   pairs/{pairId}/specialDays/{id} SpecialDay.toJson() から id を除いたもの (誕生日などの記念日)
//   invites/{code}                  { pairId, createdBy }          作るだけ。読めない (参加は Cloud Functions の joinPair)。
//                                                                  再発行のときに古いものを消す。作ってから 7 日で使えなくなる
// 項目名は端末の中に保存する JSON と同じにする。
// places・plans・memories・specialDays の createdAt・updatedAt はサーバーの時刻 (Timestamp)。
// 作るときは両方、直すときは updatedAt だけを FieldValue.serverTimestamp() で書く (ルールも request.time との一致を求める)。
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../domain/ids.dart';
import '../domain/busy_days.dart';
import '../domain/models.dart';
import '../domain/questions.dart';
import 'app_repository.dart';
import 'auth_service.dart';

/// Cloud Functions の joinPair を呼ぶ。失敗は FirebaseException (FirebaseFunctionsException) で返る。
typedef JoinPairCall = Future<void> Function({
  required String code,
  required String name,
});

/// joinPair が返すエラーのコード (firebase/functions/src/join.ts) を、画面に出す理由にする。
PairJoinError pairJoinErrorFromCode(String code) => switch (code) {
  'invalid-argument' || 'not-found' => PairJoinError.notFound,
  'failed-precondition' => PairJoinError.pairFull,
  'permission-denied' => PairJoinError.expired,
  'already-exists' => PairJoinError.alreadyPaired,
  'resource-exhausted' => PairJoinError.tooManyAttempts,
  _ => PairJoinError.unavailable,
};

/// 招待コードの形 (前後の空白を除き、大文字にしたもの) か。
bool isInviteCode(String code) =>
    RegExp('^[$inviteCodeChars]{$inviteCodeLength}\$').hasMatch(code);

class FirestoreAppRepository implements AppRepository {
  FirestoreAppRepository({
    required this._db,
    required this._auth,
    required this._joinPairCall,
    void Function(Object error, StackTrace stack)? onWriteError,
  }) : _onWriteError = onWriteError ?? _logWriteError;

  final FirebaseFirestore _db;
  final AuthService _auth;
  final JoinPairCall _joinPairCall;
  final void Function(Object, StackTrace) _onWriteError;

  String? _uid;
  String? _pairId;

  static void _logWriteError(Object error, StackTrace stack) {
    // 中身 (場所の名前・メモ) はログに出さない。エラーだけ
    debugPrint('Firestore への書き込みに失敗した: $error');
  }

  String get _me => _uid ?? (throw StateError('watch() の前に書き込んだ'));

  DocumentReference<Map<String, dynamic>> get _pair =>
      _db.doc('pairs/${_pairId ?? (throw StateError('ペアがない'))}');

  static Map<String, Object?> _withoutId(Map<String, Object?> json) =>
      {...json}..remove('id');

  /// 文書の中身に id を足す。作った時刻・直した時刻 (Timestamp) は DateTime にする。
  /// 書いた直後でサーバーの時刻がまだ決まっていない (null) あいだは、端末の時刻 (いま) で読む
  /// (cloud_firestore の snapshots() には ServerTimestampBehavior.estimate を渡す口がない)。
  static Map<String, Object?> _withId(
    DocumentSnapshot<Map<String, dynamic>> d,
  ) {
    final json = {...?d.data(), 'id': d.id};
    for (final key in const ['createdAt', 'updatedAt']) {
      if (!json.containsKey(key)) continue;
      json[key] = switch (json[key]) {
        final Timestamp t => t.toDate(),
        null => DateTime.now(),
        final other => other,
      };
    }
    return json;
  }

  /// 作るときの書き込み。作った時刻と直した時刻はサーバーの時刻。
  static Map<String, Object?> _forCreate(Map<String, Object?> json) => {
    ..._withoutId(json),
    'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  };

  /// pairs/{pairId} の文書を Pair にする。unpairedAt は Timestamp で書くので DateTime に置き換える。
  /// 自分が解除した直後で、サーバーの時刻がまだ決まっていない (null) あいだは、端末の時刻で解除済みとして出す
  /// (圏外で解除したときに、画面が解除前に戻らないように)。
  static Pair pairFromSnapshot(DocumentSnapshot<Map<String, dynamic>> s) {
    final json = _withId(s);
    json['unpairedAt'] = switch (json['unpairedAt']) {
      final Timestamp t => t.toDate(),
      null when json['unpairedBy'] != null => DateTime.now(),
      final other => other,
    };
    // 発行した時刻もサーバーの時刻。決まるまでは端末の時刻で出す
    json['inviteIssuedAt'] = switch (json['inviteIssuedAt']) {
      final Timestamp t => t.toDate(),
      null when s.metadata.hasPendingWrites => DateTime.now(),
      final other => other,
    };
    return Pair.fromJson(json);
  }

  /// 文書をモデルにする。読めなければ (アプリを通さずに書かれた形のもの) ログに残して null。
  static T? tryParse<T>(
    DocumentSnapshot<Map<String, dynamic>> d,
    T Function(Map<String, Object?>) fromJson,
  ) {
    try {
      return fromJson(_withId(d));
    } on Object catch (e) {
      debugPrint('読めない文書を飛ばした: ${d.reference.path} ($e)');
      return null;
    }
  }

  /// 書き込みの完了 (サーバーの受け取り) を待たない。
  /// 書いたものはすぐ端末のキャッシュに入って [watch] に流れ、圏外なら通信が戻ったときに送られる。
  /// 待つと圏外で画面が止まる (pr-review 2.6)。ルールで拒まれたものはキャッシュから戻り、[watch] にも反映される。
  Future<void> _fire(Future<void> write) {
    unawaited(write.catchError(_onWriteError));
    return Future.value();
  }

  @override
  bool get canJoinByCode => true;

  /// ペアの文書を、手元の写しではなくサーバーから読んでみる。8 秒で届かなければ、届かないとみなす。
  @override
  Future<bool> reachServer() async {
    if (_pairId == null) return true;
    try {
      await _pair
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 8));
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Stream<AppData> watch() {
    final out = StreamController<AppData>();
    final pairSubs = <StreamSubscription<Object?>>[];
    StreamSubscription<Object?>? userSub;
    var cancelled = false;

    void cancelPair() {
      for (final s in pairSubs) {
        unawaited(s.cancel());
      }
      pairSubs.clear();
    }

    out.onListen = () async {
      final String uid;
      try {
        uid = await _auth.signIn();
      } on Object catch (e, s) {
        if (!cancelled) out.addError(e, s);
        return;
      }
      if (cancelled) return;
      _uid = uid;
      var started = false;
      String? listening;
      // サーバーが受け取ったこと (hasPendingWrites が false になる) は中身の変化ではないので、
      // includeMetadataChanges を付けないと流れてこず、ペアの下を読みに行かないままになる
      // (偽物の Firestore では起きない。integration_test/firebase_emulator_test.dart で見つけた)
      userSub = _db
          .doc('users/$uid')
          .snapshots(includeMetadataChanges: true)
          .listen((snap) {
            // ペアを作った直後は、サーバーにペアができる前にペアの下を読みに行くとルールで拒まれる。
            // users/{uid} はペアと同じ書き込みで作るので、サーバーが受け取ってから読みに行く
            // (そのあいだ画面は AppController が先に変えた状態のまま)。
            // 起動して最初の 1 回は待たない (圏外のまま開き直したときに、読み込み中で止まらないように)
            if (started && snap.metadata.hasPendingWrites) return;
            final pairId = snap.data()?['pairId'] as String?;
            if (started && pairId == listening) return;
            started = true;
            cancelPair();
            listening = pairId;
            _pairId = pairId;
            if (pairId == null) {
              out.add(AppData(uid: uid));
            } else {
              _listenPair(uid, pairId, pairSubs, out);
            }
          }, onError: out.addError);
    };
    out.onCancel = () async {
      cancelled = true;
      cancelPair();
      await userSub?.cancel();
    };
    return out.stream;
  }

  void _listenPair(
    String uid,
    String pairId,
    List<StreamSubscription<Object?>> subs,
    StreamController<AppData> out,
  ) {
    final pairRef = _db.doc('pairs/$pairId');
    Pair? pair;
    var pairLoaded = false;
    List<Place>? places;
    List<Plan>? plans;
    List<Memory>? memories;
    List<SpecialDay>? specialDays;
    Map<String, Set<DateTime>>? busy;
    Map<String, Map<String, DateTime>>? progress;
    List<Answer>? myAnswers;
    // 自分の答えのうち、サーバーが受け取ったものの質問 ID
    var myAnswersOnServer = <String>{};
    // 読めた相手の答え (質問の ID → 答え)。答えは書き直せないので、一度読めば読み直さない
    final partnerAnswers = <String, Answer>{};
    final fetching = <String>{};

    // 8 つがそろってから流す (途中でペアがない画面を出さない)。相手の答えは待たない
    void emit() {
      // ペアから抜けた ([leavePair])・別のペアを作ったあとは、前のペアの変更を流さない
      // (users/{uid} の変更がサーバーに届くまで、前のペアの購読は残っている)
      if (_pairId != pairId) return;
      if (!pairLoaded ||
          places == null ||
          plans == null ||
          memories == null ||
          specialDays == null ||
          busy == null ||
          progress == null ||
          myAnswers == null) {
        return;
      }
      out.add(
        AppData(
          uid: uid,
          pair: pair,
          places: places!,
          plans: plans!,
          memories: memories!,
          specialDays: specialDays!,
          busy: busy!,
          answers: [...myAnswers!, ...partnerAnswers.values],
          questionProgress: progress!,
        ),
      );
    }

    // 自分も相手も答えた質問の、相手の答えを読む。ルールは「自分の答えがサーバーにあること」を求めるので、
    // 自分の答えをサーバーが受け取ってから読む (受け取ると自分の答えの購読がもう一度流れて、ここに来る)。
    // 読めなかったときはログだけ残し、次に購読が流れたときに読み直す (アプリ全体はエラーにしない)
    void fetchPartnerAnswers() {
      final partner = pair?.partnerOf(uid);
      final p = progress;
      if (partner == null || p == null) return;
      for (final MapEntry(key: qid, value: who) in p.entries) {
        if (!who.containsKey(partner) ||
            !myAnswersOnServer.contains(qid) ||
            partnerAnswers.containsKey(qid) ||
            !fetching.add(qid)) {
          continue;
        }
        unawaited(
          pairRef
              .collection('answers')
              .doc(answerDocId(qid, partner))
              .get()
              .then(
                (s) {
                  fetching.remove(qid);
                  final json = s.data();
                  if (json == null) return;
                  partnerAnswers[qid] = Answer.fromJson(json);
                  emit();
                },
                onError: (Object e, StackTrace _) {
                  fetching.remove(qid);
                  // 中身は出さない。エラーだけ
                  debugPrint('相手の答えを読めなかった: $e');
                },
              ),
        );
      }
    }

    // 届いた一覧のうち、変わった文書だけを読み直す (変わるたびに全部をモデルにしない。docChanges)
    final placeDocs = _ParsedDocs(Place.fromJson);
    final planDocs = _ParsedDocs(Plan.fromJson);
    final memoryDocs = _ParsedDocs(Memory.fromJson);
    final specialDayDocs = _ParsedDocs(SpecialDay.fromJson);

    subs
      ..add(
        pairRef.snapshots().listen((s) {
          pair = s.exists ? pairFromSnapshot(s) : null;
          pairLoaded = true;
          emit();
          fetchPartnerAnswers();
        }, onError: out.addError),
      )
      ..add(
        pairRef.collection('places').orderBy('createdAt').snapshots().listen((
          q,
        ) {
          places = placeDocs.update(q);
          emit();
        }, onError: out.addError),
      )
      ..add(
        pairRef.collection('plans').orderBy('date').snapshots().listen((q) {
          plans = planDocs.update(q);
          emit();
        }, onError: out.addError),
      )
      ..add(
        pairRef.collection('memories').orderBy('date').snapshots().listen((q) {
          memories = memoryDocs.update(q);
          emit();
        }, onError: out.addError),
      )
      ..add(
        pairRef.collection('specialDays').orderBy('date').snapshots().listen((
          q,
        ) {
          specialDays = specialDayDocs.update(q);
          emit();
        }, onError: out.addError),
      )
      // 「予定あり」の日。文書の id は uid (本人だけが書ける。firestore.rules)
      ..add(
        pairRef.collection('busy').snapshots().listen((q) {
          busy = {
            for (final d in q.docs) d.id: busyDaysFromJson(d.data()['days']),
          };
          emit();
        }, onError: out.addError),
      )
      // 今日の質問に、だれがいつ答えたか。文書の id は質問の ID
      ..add(
        pairRef.collection('questions').snapshots().listen((q) {
          progress = {
            for (final d in q.docs)
              d.id: questionProgressFromJson(d.data()['answeredOn']),
          };
          emit();
          fetchPartnerAnswers();
        }, onError: out.addError),
      )
      // 自分の答え。ルールは自分の答えの一覧しか許さないので、uid で絞る。
      // サーバーが受け取ったか (hasPendingWrites) が変わったときも流れるようにして、相手の答えを読みに行く
      ..add(
        pairRef
            .collection('answers')
            .where('uid', isEqualTo: uid)
            .snapshots(includeMetadataChanges: true)
            .listen((q) {
              myAnswers = [for (final d in q.docs) Answer.fromJson(d.data())];
              myAnswersOnServer = {
                for (final d in q.docs)
                  if (!d.metadata.hasPendingWrites)
                    d.data()['questionId'] as String,
              };
              emit();
              fetchPartnerAnswers();
            }, onError: out.addError),
      );
  }

  @override
  Future<void> createPair(Pair pair) {
    final uid = _me;
    final batch = _db.batch()
      // 招待コードを発行した時刻は、サーバーの時刻にする (ルールも request.time との一致を求める)
      ..set(_db.doc('pairs/${pair.id}'), {
        ..._withoutId(pair.toJson()),
        'inviteIssuedAt': FieldValue.serverTimestamp(),
      })
      // 招待コードから相手がペアを探すための索引。コードが重なったら作れず (ルールで拒まれ)、
      // users/{uid} も戻るのでペアリングの画面に戻る。もう一度はじめると別のコードになる
      ..set(_db.doc('invites/${pair.inviteCode}'), {
        'pairId': pair.id,
        'createdBy': uid,
      })
      ..set(_db.doc('users/$uid'), {
        'pairId': pair.id,
      }, SetOptions(merge: true));
    _pairId = pair.id;
    return _fire(batch.commit());
  }

  /// 新しいコードの索引を作り、ペアのコードを書き換え、古いコードの索引を消す (1 回の書き込みで)。
  /// 相手が加わったあとはルールで拒まれる。
  @override
  Future<void> reissueInviteCode({
    required String oldCode,
    required String newCode,
  }) {
    final uid = _me;
    final batch = _db.batch()
      ..set(_db.doc('invites/$newCode'), {'pairId': _pairId, 'createdBy': uid})
      ..update(_pair, {
        'inviteCode': newCode,
        'inviteIssuedAt': FieldValue.serverTimestamp(),
      });
    if (isInviteCode(oldCode) && oldCode != newCode) {
      batch.delete(_db.doc('invites/$oldCode'));
    }
    return _fire(batch.commit());
  }

  @override
  Future<void> updatePair({String? myName, DateTime? startedOn}) {
    final uid = _me;
    return _fire(
      _pair.update({
        'names.$uid': ?myName,
        if (startedOn != null) 'startedOn': ymd(startedOn),
      }),
    );
  }

  @override
  Future<void> joinPair({required String code, required String myName}) async {
    final normalized = normalizeInviteCode(code);
    if (!isInviteCode(normalized)) {
      throw const PairJoinException(PairJoinError.notFound);
    }
    try {
      await _joinPairCall(code: normalized, name: myName);
    } on FirebaseException catch (e) {
      throw PairJoinException(pairJoinErrorFromCode(e.code));
    }
    // 参加すると Cloud Functions が users/{uid} に pairId を書き、watch() がペアを読みに行く
  }

  @override
  Future<void> addPlace(Place place) => _fire(
    _pair.collection('places').doc(place.id).set(_forCreate(place.toJson())),
  );

  @override
  Future<void> updatePlace(Place place) {
    // 保存した人・保存した日時は書かない。直した時刻はサーバーの時刻
    final json = _withoutId(place.toJson())
      ..remove('addedBy')
      ..remove('createdAt')
      ..['updatedAt'] = FieldValue.serverTimestamp();
    return _fire(_pair.collection('places').doc(place.id).update(json));
  }

  @override
  Future<void> deletePlace(String placeId) =>
      _fire(_pair.collection('places').doc(placeId).delete());

  @override
  Future<void> addPlan(Plan plan) => _fire(
    _pair.collection('plans').doc(plan.id).set(_forCreate(plan.toJson())),
  );

  /// アプリが書ける項目だけを書く (作った人・作った時刻は変えない。firestore.rules の plans)。
  @override
  Future<void> updatePlan(Plan plan) => _fire(
    _pair.collection('plans').doc(plan.id).update({
      'title': plan.title,
      'date': ymd(plan.date),
      'endDate': ymd(plan.lastDay),
      'placeIds': plan.placeIds,
      'address': plan.address,
      'updatedAt': FieldValue.serverTimestamp(),
      // 時刻を外したら消す
      'startTime': plan.startTime ?? FieldValue.delete(),
    }),
  );

  /// 行かなかったときは true を書き、取り消したら項目ごと消す。
  @override
  Future<void> setPlanSkipped(String planId, bool skipped) => _fire(
    _pair.collection('plans').doc(planId).update({
      'skipped': skipped ? true : FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    }),
  );

  @override
  Future<void> deletePlan(String planId) =>
      _fire(_pair.collection('plans').doc(planId).delete());

  @override
  Future<void> addSpecialDay(SpecialDay day) => _fire(
    _pair.collection('specialDays').doc(day.id).set(_forCreate(day.toJson())),
  );

  /// 作った人・作った時刻は書かない。
  @override
  Future<void> updateSpecialDay(SpecialDay day) => _fire(
    _pair.collection('specialDays').doc(day.id).update({
      'kind': day.kind.name,
      'title': day.title,
      'date': ymd(day.date),
      'yearly': day.yearly,
      'updatedAt': FieldValue.serverTimestamp(),
    }),
  );

  @override
  Future<void> deleteSpecialDay(String dayId) =>
      _fire(_pair.collection('specialDays').doc(dayId).delete());

  @override
  Future<void> addMemory(Memory memory) => _fire(
    _pair
        .collection('memories')
        .doc(memory.id)
        .set(_forCreate(memory.toJson())),
  );

  /// 作った人・予定とのつながりは書かない。写真は、足したもの・外したものだけを書く
  /// (並び全体を書くと、相手が同時に足した写真を消してしまう。パスは storagePhotoPath と同じもの)。
  /// 1 回の書き込みで同じ項目に足す・外すを両方はできないので、外すのは別に書く (書いた順に届く)。
  /// 外した写真の Storage のファイルは、この変更がサーバーに届いたあとで Cloud Functions が消す。
  @override
  Future<void> updateMemory(
    Memory memory, {
    List<String> addedPhotos = const [],
    List<String> removedPhotos = const [],
    bool photosOnly = false,
  }) {
    final doc = _pair.collection('memories').doc(memory.id);
    final batch = _db.batch()
      ..update(doc, {
        if (!photosOnly) ...{
          'title': memory.title,
          'date': ymd(memory.date),
          'endDate': ymd(memory.lastDay),
          'placeIds': memory.placeIds,
        },
        if (addedPhotos.isNotEmpty)
          'photos': FieldValue.arrayUnion(addedPhotos),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    if (removedPhotos.isNotEmpty) {
      batch.update(doc, {
        'photos': FieldValue.arrayRemove(removedPhotos),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    return _fire(batch.commit());
  }

  @override
  Future<void> deleteMemory(String memoryId) =>
      _fire(_pair.collection('memories').doc(memoryId).delete());

  /// unpairedAt はサーバーの時刻にする。ルールも request.time との一致を求める
  /// (端末の時刻をずらして、相手が書き出せる 30 日を縮められないように)。
  @override
  Future<void> unpair({required DateTime at}) {
    final uid = _me;
    return _fire(
      _pair.update({
        'unpairedAt': FieldValue.serverTimestamp(),
        'unpairedBy': uid,
      }),
    );
  }

  @override
  Future<void> setBusyDays(Set<DateTime>? days) {
    final ref = _pair.collection('busy').doc(_me);
    if (days == null) return _fire(ref.delete());
    return _fire(
      ref.set({
        'days': [for (final d in days) ymd(d)]..sort(),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
    );
  }

  /// 答えと「だれがいつ答えたか」を 1 つのバッチで書く (ルールは、同じ書き込みで自分の答えができることを求める)。
  /// answeredOn は自分のキーだけを merge で書くので、相手が同時に答えても消し合わない。
  @override
  Future<void> answerQuestion(Answer answer) {
    final batch = _db.batch()
      ..set(
        _pair
            .collection('answers')
            .doc(answerDocId(answer.questionId, answer.uid)),
        answer.toJson(),
      )
      ..set(_pair.collection('questions').doc(answer.questionId), {
        'answeredOn': {answer.uid: ymd(answer.answeredAt)},
      }, SetOptions(merge: true));
    return _fire(batch.commit());
  }

  /// users/{uid} の pairId を消す。watch() がそれを受けてペアリングの前の状態を流す。
  @override
  Future<void> leavePair() {
    final uid = _me;
    _pairId = null;
    return _fire(_db.doc('users/$uid').update({'pairId': FieldValue.delete()}));
  }
}

/// コレクションの購読で届いた文書を、ID ごとにモデルにして覚えておく。届くたびに、変わった文書 (docChanges) だけを読み直し、
/// 並びは届いた一覧 (問い合わせの順) に合わせる。読めない文書は飛ばす ([FirestoreAppRepository.tryParse])。
class _ParsedDocs<T> {
  _ParsedDocs(this.fromJson);

  final T Function(Map<String, Object?>) fromJson;
  final _byId = <String, T?>{};

  List<T> update(QuerySnapshot<Map<String, dynamic>> q) {
    for (final c in q.docChanges) {
      if (c.type == DocumentChangeType.removed) {
        _byId.remove(c.doc.id);
      } else {
        _byId[c.doc.id] = FirestoreAppRepository.tryParse(c.doc, fromJson);
      }
    }
    return [
      for (final d in q.docs)
        if (_byId[d.id] case final T v) v,
    ];
  }
}
