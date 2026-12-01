// 週末の案 (docs/PRODUCT.md・docs/DESIGN.md の「週末の案」)。案を作るのも設定を書くのもサーバー
// (firebase/functions/src/suggestion/)。アプリは読んで出し、操作は Cloud Functions を呼ぶ (data/weekend_service.dart)。
//
// 置き場所 (firebase/firestore.rules):
//   pairs/{pairId}.weekend                     { active, stationId, stationName, genres: { uid: [好きな過ごし方] } }
//   pairs/{pairId}/suggestions/{その週末の土曜}  { date, title, reasons, budgetText, weatherSummary, stops, status, skipCount }
//   stations/{id}                              { name, kana, regionId }  ログインした人は読める (駅を選ぶため)
import 'busy_days.dart';
import 'models.dart';

/// 好きな過ごし方。名前 (name) をサーバーに送る (firebase/functions/src/suggestion/compose.ts の GENRES と合わせる)。
/// 並びは設定の画面に出す順。
enum Genre {
  cafe,
  food,
  art,
  nature,
  shopping,
  workshop,
  music;

  static Genre? tryParse(Object? name) =>
      values.where((g) => g.name == name).firstOrNull;
}

/// 自分の好きな過ごし方は、いくつまで選べるか (サーバーの MAX_GENRES と合わせる)。
const maxGenres = 3;

/// 1 週に、別の案を見られる回数 (サーバーの MAX_SKIPS_PER_WEEK と合わせる)。
const maxSkipsPerWeek = 5;

/// 案を届けている地域 (駅の regionId)。ほかの地域の駅も選べるが、案は出ない。
const servedRegions = {'tokyo'};

/// ペアの週末の案の設定。書くのはサーバーだけ。
class const WeekendSettings({
  /// 案を届けているか。「週末の案を止める」で false になる (駅と好きな過ごし方は残る)。
  required final bool active,
  required final String stationId,
  required final String stationName,

  /// 出かける駅の位置 (行きたい場所を「駅から近い順」に並べるため)。
  final PlaceLocation? stationLocation,

  /// uid → その人の好きな過ごし方。選んでいない人はない。
  final Map<String, List<Genre>> genres = const {},
}) {
  /// pairs/{pairId}.weekend を読む。まだ設定していない・形が違えば null。
  static WeekendSettings? tryParse(Object? json) {
    if (json is! Map) return null;
    final stationId = json['stationId'];
    if (stationId is! String) return null;
    final raw = json['genres'];
    return WeekendSettings(
      active: json['active'] == true,
      stationId: stationId,
      stationName: json['stationName'] as String? ?? '',
      stationLocation: PlaceLocation.tryParse(
        json['stationLat'],
        json['stationLng'],
      ),
      genres: {
        if (raw is Map)
          for (final MapEntry(:key, :value) in raw.entries)
            if (key is String && value is List)
              key: [for (final g in value) ?Genre.tryParse(g)],
      },
    );
  }
}

/// その週末の案。
class const WeekendSuggestion({
  /// その週末の土曜の `yyyy-MM-dd` (文書の ID)。別の案・この案で行くで送る。
  required final String weekId,

  /// 出かける日 (土曜か日曜)。
  required final DateTime date,
  required final String title,
  required final List<PlanStop> stops,

  /// なぜ今 (1〜2 行)。
  final List<String> reasons = const [],

  /// 分かっている料金。分からなければ null (予算の節を出さない)。
  final String? budgetText,
  final String? weatherSummary,
  final bool accepted = false,

  /// この週に別の案を見た回数。
  final int skipCount = 0,
}) {
  bool get canSkip => !accepted && skipCount < maxSkipsPerWeek;

  /// suggestions/{weekId} を読む。形が違えば null (案がないものとして、カードを出さない)。
  static WeekendSuggestion? tryParse(String weekId, Object? json) {
    if (json is! Map) return null;
    final date = parseDayKey(json['date']), title = json['title'];
    if (date == null || title is! String) return null;
    final stops = PlanStop.listFromJson(json['stops']);
    if (stops.isEmpty) return null;
    final reasons = json['reasons'], skips = json['skipCount'];
    return WeekendSuggestion(
      weekId: weekId,
      date: date,
      title: title,
      stops: stops,
      reasons: [
        if (reasons is List)
          for (final r in reasons)
            if (r is String) r,
      ],
      budgetText: json['budgetText'] as String?,
      weatherSummary: json['weatherSummary'] as String?,
      accepted: json['status'] == 'accepted',
      skipCount: skips is num ? skips.toInt() : 0,
    );
  }
}

/// 案の材料にする駅。
class const Station({
  required final String id,
  required final String name,
  final String kana = '',
  final String regionId = '',
}) {
  /// 案を届けている地域の駅か。地域が分からない (保存してある設定から作った) ときは、届けているものとする。
  bool get isServed => regionId.isEmpty || servedRegions.contains(regionId);
}

/// 今週末の土曜 (月〜土はその週の土曜、日曜は前の日)。案の文書の ID (サーバーの weekendSaturday と同じ)。
DateTime weekendSaturday(DateTime today) {
  final d = dateOnly(today);
  // DateTime.weekday は月曜が 1、日曜が 7
  return d.weekday == DateTime.sunday
      ? DateTime(d.year, d.month, d.day - 1)
      : DateTime(d.year, d.month, d.day + DateTime.saturday - d.weekday);
}

/// 予定が、今週末 (土日) に入っているか。入っていれば、もう決まっているので案のカードを出さない。
bool hasPlanThisWeekend(Iterable<Plan> plans, DateTime today) {
  final sat = weekendSaturday(today);
  final sun = DateTime(sat.year, sat.month, sat.day + 1);
  final from = dateOnly(today);
  return plans.any(
    (p) => (p.date == sat || p.date == sun) && !p.date.isBefore(from),
  );
}

/// ペアの週末の案の、いまの様子。
class const WeekendState({
  final WeekendSettings? settings,

  /// 今週末の案。まだない (木曜より前・作れなかった) なら null。
  final WeekendSuggestion? suggestion,
});

/// ホームの週末の案のカード (docs/DESIGN.md の「02 ホームのカード」)。
enum WeekendCard {
  /// ① まだ設定していない。「週末の案を受け取る」
  intro,

  /// ② 今週末の案がある。
  suggestion,

  /// ② と、その下に ③ (相手だけが好きな過ごし方を選んだ。自分はまだ)。
  suggestionAskGenres,
}

/// ホームに出す週末の案のカード。出さなければ null。
/// [introSnoozed] は ① を「あとで」で閉じてから 7 日たっていない・2 回閉じたとき。
WeekendCard? weekendCardFor({
  required WeekendState state,
  required AppData data,
  required DateTime today,
  required bool introSnoozed,
}) {
  final pair = data.pair;
  // ペア向けの機能なので、相手が加わってから。解除したあとは出さない
  if (pair == null || !pair.isComplete || pair.isUnpaired) return null;
  final settings = state.settings;
  if (settings == null) return introSnoozed ? null : WeekendCard.intro;
  // 止めたペアには、① も案も出さない (自分たちで止めたので。設定からまた始められる)
  final s = state.suggestion;
  if (!settings.active ||
      s == null ||
      s.accepted ||
      s.date.isBefore(dateOnly(today)) ||
      hasPlanThisWeekend(data.plans, today)) {
    return null;
  }
  final partner = pair.partnerOf(data.uid);
  final partnerChose = settings.genres[partner]?.isNotEmpty ?? false;
  final iChose = settings.genres[data.uid]?.isNotEmpty ?? false;
  return partnerChose && !iChose
      ? WeekendCard.suggestionAskGenres
      : WeekendCard.suggestion;
}
