// 週末の案の読み書き (docs/DESIGN.md の「週末の案」)。Firebase につないだ版だけで使う。
// 案と設定はサーバーが書き、アプリは読むだけ (firebase/firestore.rules)。操作は Cloud Functions を呼ぶ
// (firebase/functions/src/suggestion/functions.ts)。Firebase の実装は firebase_weekend_service.dart。
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/weekend.dart';

/// 別の案にする理由 (選ばなくてもよい)。名前 (name) をサーバーに送る。
enum SkipReason { far, notInMood, beenThere }

/// 別の案を見た結果。
enum SkipOutcome {
  /// 次の案にした (相手の画面の案も変わる)。
  changed,

  /// 変わらなかった (相手が先に決めた・同時に押した)。
  unchanged,

  /// 次の案が作れなかった。今の案が残る。
  noCandidates,

  /// 今週の別の案の回数を使い切った。
  limitReached,
}

enum WeekendError {
  /// 通信できない・サーバーの不具合。
  unavailable,

  /// いまの状態ではできない (案の日が過ぎた・相手がいない・前の週の案)。
  notAllowed,

  /// 案・駅が見つからない。
  notFound,

  /// 呼んだ回数が多すぎる (しばらく待つ)。
  tooMany,
}

class const WeekendException(final WeekendError error) implements Exception {
  @override
  String toString() => 'WeekendException(${error.name})';
}

abstract interface class WeekendService {
  /// ペアの設定と、[weekId] の週の案。変わるたびに流れる (相手が別の案を見たときも)。
  Stream<WeekendState> watch({required String pairId, required String weekId});

  /// 名前・読みの頭が [query] の駅 (10 件まで)。
  Future<List<Station>> searchStations(String query);

  /// 出かける駅 (ペアで 1 つ) と、自分の好きな過ごし方を保存して、案を届けはじめる。
  /// 止めていた・はじめてなら、その場で今週末の案を作る。作れたら true。
  Future<bool> saveSettings({
    required String stationId,
    required List<Genre> genres,
  });

  /// ふたりの分の案を止める。駅と好きな過ごし方は残る。
  Future<void> stop();

  Future<SkipOutcome> skip({required String weekId, SkipReason? reason});

  /// この案で行く。案の日にふたりの予定ができる (予定は [AppRepository.watch] から届く)。
  Future<void> accept({required String weekId});
}

/// 週末の案。Firebase につないでいない版は null (カードも設定も出さない)。
final weekendServiceProvider = Provider<WeekendService?>((ref) => null);
