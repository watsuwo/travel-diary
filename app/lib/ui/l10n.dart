// 画面の文言。文言そのものは lib/l10n/app_ja.arb・app_en.arb に置く (pr-review 2.4)。
// ドメインは Flutter に頼らないよう種類と数だけを持ち、表示名はここで端末の言語に合わせて作る。
import 'package:material_ui/material_ui.dart';

import '../data/app_repository.dart';
import '../domain/anniversary.dart';
import '../domain/models.dart';
import '../domain/special_days.dart';
import '../domain/weekend.dart';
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

/// 記念日 (誕生日など) の表示名。[on] はその日 (年がわかれば、年齢や周年を足す)。
String specialDayLabel(AppLocalizations l, SpecialDay day, [DateTime? on]) {
  final years = on == null ? 0 : yearsOn(day, on);
  return switch (day.kind) {
    SpecialDayKind.birthday =>
      years > 0
          ? l.specialDayBirthdayAgeLabel(day.title, years)
          : l.specialDayBirthdayLabel(day.title),
    SpecialDayKind.other =>
      years > 0 ? l.specialDayYearsLabel(day.title, years) : day.title,
  };
}

/// 行きたい場所のタグのアイコン (一覧・保存シートで同じものを使う)。
IconData placeTagIcon(PlaceTag tag) => switch (tag) {
  PlaceTag.food => Icons.restaurant,
  PlaceTag.shop => Icons.shopping_bag,
  PlaceTag.sightseeing => Icons.photo_camera,
  PlaceTag.nature => Icons.park,
  PlaceTag.trip => Icons.luggage,
  PlaceTag.other => Icons.more_horiz,
};

/// 行きたい場所のタグの表示名。
String placeTagLabel(AppLocalizations l, PlaceTag tag) => switch (tag) {
  PlaceTag.food => l.placeTagFood,
  PlaceTag.shop => l.placeTagShop,
  PlaceTag.sightseeing => l.placeTagSightseeing,
  PlaceTag.nature => l.placeTagNature,
  PlaceTag.trip => l.placeTagTrip,
  PlaceTag.other => l.placeTagOther,
};

/// 招待コードで参加できなかった理由の文。
String pairJoinErrorMessage(AppLocalizations l, PairJoinError e) => switch (e) {
  PairJoinError.serverRequired => l.pairJoinServerRequired,
  PairJoinError.notFound => l.pairJoinNotFound,
  PairJoinError.expired => l.pairJoinExpired,
  PairJoinError.pairFull => l.pairJoinPairFull,
  PairJoinError.alreadyPaired => l.pairJoinAlreadyPaired,
  PairJoinError.unavailable => l.pairJoinUnavailable,
  PairJoinError.tooManyAttempts => l.pairJoinTooManyAttempts,
};

/// 好きな過ごし方の表示名 (用語集の「好きな過ごし方」)。
String genreLabel(AppLocalizations l, Genre g) => switch (g) {
  Genre.cafe => l.weekendGenreCafe,
  Genre.food => l.weekendGenreFood,
  Genre.art => l.weekendGenreArt,
  Genre.nature => l.weekendGenreNature,
  Genre.shopping => l.weekendGenreShopping,
  Genre.workshop => l.weekendGenreWorkshop,
  Genre.music => l.weekendGenreMusic,
};
