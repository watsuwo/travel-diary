// 週末の案を Firestore から読み、Cloud Functions で操作する (data/weekend_service.dart)。
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/weekend.dart';
import 'weekend_service.dart';

/// 関数を呼ぶ。返り値は関数の返した値 (Map)。失敗は FirebaseFunctionsException。
typedef WeekendCall = Future<Object?> Function(String name, Object? data);

/// Cloud Functions のエラーのコードを、画面に出す理由にする。
WeekendError weekendErrorFromCode(String code) => switch (code) {
  'failed-precondition' || 'invalid-argument' => WeekendError.notAllowed,
  'not-found' => WeekendError.notFound,
  'resource-exhausted' => WeekendError.tooMany,
  _ => WeekendError.unavailable,
};

/// skipSuggestion の返り値 (generate.ts の GenerateResult の kind) を、画面で分ける結果にする。
SkipOutcome skipOutcomeFromKind(Object? kind) => switch (kind) {
  'created' => SkipOutcome.changed,
  // ふたりとも予定が入った週も、次の案は作れない
  'noCandidates' || 'noFreeDay' => SkipOutcome.noCandidates,
  'skipLimit' => SkipOutcome.limitReached,
  _ => SkipOutcome.unchanged,
};

/// 駅を探す文字。前後の空白を除き、カタカナはひらがなにする (読みはひらがなで持つ)。
String normalizeStationQuery(String query) => String.fromCharCodes([
  for (final c in query.trim().runes) c >= 0x30A1 && c <= 0x30F6 ? c - 0x60 : c,
]);

class FirebaseWeekendService implements WeekendService {
  FirebaseWeekendService({required this._db, required this._call});

  final FirebaseFirestore _db;
  final WeekendCall _call;

  Future<T> _guard<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on FirebaseException catch (e) {
      throw WeekendException(weekendErrorFromCode(e.code));
    }
  }

  @override
  Stream<WeekendState> watch({required String pairId, required String weekId}) {
    final pairRef = _db.doc('pairs/$pairId');
    late final StreamController<WeekendState> out;
    final subs = <StreamSubscription<Object?>>[];
    WeekendSettings? settings;
    WeekendSuggestion? suggestion;
    var gotPair = false, gotSuggestion = false;
    void emit() {
      if (gotPair && gotSuggestion) {
        out.add(WeekendState(settings: settings, suggestion: suggestion));
      }
    }

    out = StreamController<WeekendState>(
      onListen: () {
        subs
          ..add(
            pairRef.snapshots().listen((s) {
              settings = WeekendSettings.tryParse(s.data()?['weekend']);
              gotPair = true;
              emit();
            }, onError: out.addError),
          )
          ..add(
            pairRef.collection('suggestions').doc(weekId).snapshots().listen((
              s,
            ) {
              suggestion = WeekendSuggestion.tryParse(weekId, s.data());
              gotSuggestion = true;
              emit();
            }, onError: out.addError),
          );
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
      },
    );
    return out.stream;
  }

  @override
  Future<List<Station>> searchStations(String query) => _guard(() async {
    final q = normalizeStationQuery(query);
    if (q.isEmpty) return const [];
    // 頭が同じもの (「」は文字の並びのいちばん後ろ)。読みと名前の両方で探す
    Future<QuerySnapshot<Map<String, dynamic>>> prefix(String field) => _db
        .collection('stations')
        .orderBy(field)
        .startAt([q])
        .endAt(['$q'])
        .limit(10)
        .get();
    final results = await Future.wait([prefix('kana'), prefix('name')]);
    final byId = <String, Station>{};
    for (final d in results.expand((r) => r.docs)) {
      final j = d.data();
      final name = j['name'];
      if (name is! String) continue;
      byId[d.id] = Station(
        id: d.id,
        name: name,
        kana: j['kana'] as String? ?? '',
        regionId: j['regionId'] as String? ?? '',
      );
    }
    return [...byId.values]..sort((a, b) => a.kana.compareTo(b.kana));
  });

  @override
  Future<bool> saveSettings({
    required String stationId,
    required List<Genre> genres,
  }) => _guard(() async {
    final res = await _call('saveWeekendSettings', {
      'stationId': stationId,
      'genres': [for (final g in genres) g.name],
    });
    return res is Map && res['suggestion'] == 'created';
  });

  @override
  Future<void> stop() => _guard(() => _call('stopWeekendSuggestions', null));

  @override
  Future<SkipOutcome> skip({required String weekId, SkipReason? reason}) =>
      _guard(() async {
        final res = await _call('skipSuggestion', {
          'weekId': weekId,
          'reason': reason?.name,
        });
        return skipOutcomeFromKind(res is Map ? res['result'] : null);
      });

  @override
  Future<void> accept({required String weekId}) =>
      _guard(() => _call('acceptSuggestion', {'weekId': weekId}));
}
