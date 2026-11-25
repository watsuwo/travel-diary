// 画面の文言。文言そのものは lib/l10n/app_ja.arb・app_en.arb に置く (pr-review 2.4)。
// ドメインは Flutter に頼らないよう種類と数だけを持ち、表示名はここで端末の言語に合わせて作る。
import 'package:material_ui/material_ui.dart';

import '../data/app_repository.dart';
import '../domain/anniversary.dart';
import '../domain/models.dart';
import '../l10n/app_localizations.dart';

export '../l10n/app_localizations.dart';

extension L10nContext on BuildContext {
  /// いまの言語の文言。
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// 記念日の表示名 (3か月記念日・1周年・100日目)。
String anniversaryLabel(AppLocalizations l, Anniversary a) => switch (a.kind) {
  AnniversaryKind.monthly => l.anniversaryMonthly(a.count),
  AnniversaryKind.yearly => l.anniversaryYearly(a.count),
  AnniversaryKind.hundredDays => l.anniversaryHundredDays(a.count),
};

/// 行きたい場所のタグの表示名。
String placeTagLabel(AppLocalizations l, PlaceTag tag) => switch (tag) {
  PlaceTag.food => l.placeTagFood,
  PlaceTag.trip => l.placeTagTrip,
  PlaceTag.outing => l.placeTagOuting,
};

/// 招待コードで参加できなかった理由の文。
String pairJoinErrorMessage(AppLocalizations l, PairJoinError e) => switch (e) {
  PairJoinError.serverRequired => l.pairJoinServerRequired,
  PairJoinError.notFound => l.pairJoinNotFound,
  PairJoinError.pairFull => l.pairJoinPairFull,
  PairJoinError.alreadyPaired => l.pairJoinAlreadyPaired,
  PairJoinError.unavailable => l.pairJoinUnavailable,
};
