// 画面の文言。文言そのものは lib/l10n/app_ja.arb・app_en.arb に置く (pr-review 2.4)。
// ドメインは Flutter に頼らないよう種類と数だけを持ち、表示名はここで端末の言語に合わせて作る。
import 'package:material_ui/material_ui.dart';

import '../data/app_repository.dart';
import '../domain/anniversary.dart';
import '../domain/events.dart';
import '../domain/holidays.dart';
import '../domain/models.dart';
import '../domain/special_days.dart';
import '../l10n/app_localizations.dart';

export '../l10n/app_localizations.dart';

extension L10nContext on BuildContext {
  /// いまの言語の文言。
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// 祝日の名前 (海の日・振替休日など)。
String holidayName(AppLocalizations l, Holiday h) => switch (h) {
  Holiday.newYear => l.holidayNewYear,
  Holiday.comingOfAge => l.holidayComingOfAge,
  Holiday.foundation => l.holidayFoundation,
  Holiday.emperorBirthday => l.holidayEmperorBirthday,
  Holiday.vernalEquinox => l.holidayVernalEquinox,
  Holiday.showa => l.holidayShowa,
  Holiday.constitution => l.holidayConstitution,
  Holiday.greenery => l.holidayGreenery,
  Holiday.children => l.holidayChildren,
  Holiday.marine => l.holidayMarine,
  Holiday.mountain => l.holidayMountain,
  Holiday.respectAged => l.holidayRespectAged,
  Holiday.autumnalEquinox => l.holidayAutumnalEquinox,
  Holiday.sports => l.holidaySports,
  Holiday.culture => l.holidayCulture,
  Holiday.laborThanksgiving => l.holidayLaborThanksgiving,
  Holiday.substitute => l.holidaySubstitute,
  Holiday.citizens => l.holidayCitizens,
};

/// 祝日の短い名前 (カレンダーの日付の数字の下に、小さく出す)。
String holidayShortName(AppLocalizations l, Holiday h) => switch (h) {
  Holiday.newYear => l.holidayShortNewYear,
  Holiday.comingOfAge => l.holidayShortComingOfAge,
  Holiday.foundation => l.holidayShortFoundation,
  Holiday.emperorBirthday => l.holidayShortEmperorBirthday,
  Holiday.vernalEquinox => l.holidayShortVernalEquinox,
  Holiday.showa => l.holidayShortShowa,
  Holiday.constitution => l.holidayShortConstitution,
  Holiday.greenery => l.holidayShortGreenery,
  Holiday.children => l.holidayShortChildren,
  Holiday.marine => l.holidayShortMarine,
  Holiday.mountain => l.holidayShortMountain,
  Holiday.respectAged => l.holidayShortRespectAged,
  Holiday.autumnalEquinox => l.holidayShortAutumnalEquinox,
  Holiday.sports => l.holidayShortSports,
  Holiday.culture => l.holidayShortCulture,
  Holiday.laborThanksgiving => l.holidayShortLaborThanksgiving,
  Holiday.substitute => l.holidayShortSubstitute,
  Holiday.citizens => l.holidayShortCitizens,
};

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

/// 行きたい場所のタグのアイコン (一覧・詳細で同じものを使う)。タグがなければ、場所の共通のピン。
IconData placeTagIcon(PlaceTag? tag) => switch (tag) {
  PlaceTag.food => Icons.restaurant,
  PlaceTag.shop => Icons.shopping_bag,
  PlaceTag.sightseeing => Icons.photo_camera,
  PlaceTag.nature => Icons.park,
  PlaceTag.trip => Icons.luggage,
  null => Icons.place_outlined,
};

/// 行きたい場所のタグの表示名。
String placeTagLabel(AppLocalizations l, PlaceTag tag) => switch (tag) {
  PlaceTag.food => l.placeTagFood,
  PlaceTag.shop => l.placeTagShop,
  PlaceTag.sightseeing => l.placeTagSightseeing,
  PlaceTag.nature => l.placeTagNature,
  PlaceTag.trip => l.placeTagTrip,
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

/// イベントのジャンルの表示名。
/// イベントのジャンルのアイコン (一覧の頭のアイコン)。ジャンルがなければ催しの印。
IconData eventGenreIcon(EventGenre? g) => switch (g) {
  EventGenre.art => Icons.palette_outlined,
  EventGenre.stage => Icons.theater_comedy_outlined,
  EventGenre.music => Icons.music_note_outlined,
  EventGenre.festival => Icons.celebration_outlined,
  EventGenre.sports => Icons.directions_run,
  EventGenre.nature => Icons.park_outlined,
  EventGenre.shopping => Icons.shopping_bag_outlined,
  EventGenre.workshop => Icons.brush_outlined,
  EventGenre.cafe => Icons.local_cafe_outlined,
  EventGenre.food => Icons.restaurant,
  null => Icons.local_activity_outlined,
};

String eventGenreLabel(AppLocalizations l, EventGenre g) => switch (g) {
  EventGenre.art => l.eventGenreArt,
  EventGenre.nature => l.eventGenreNature,
  EventGenre.shopping => l.eventGenreShopping,
  EventGenre.workshop => l.eventGenreWorkshop,
  EventGenre.music => l.eventGenreMusic,
  EventGenre.stage => l.eventGenreStage,
  EventGenre.festival => l.eventGenreFestival,
  EventGenre.sports => l.eventGenreSports,
  EventGenre.cafe => l.eventGenreCafe,
  EventGenre.food => l.eventGenreFood,
};
