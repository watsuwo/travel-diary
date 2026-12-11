// イベント (docs/PRODUCT.md・docs/DESIGN.md の「イベント」)。都道府県ごとの一覧を毎日入れ替えて出し、
// 気になったものを行きたい場所に入れる。一覧を作るのはサーバー (firebase/functions/src/events/)。
//
// 置き場所 (firebase/firestore.rules):
//   eventFeeds/{regionId}       { regionId, name, nameEn, updatedAt, events: [下の EventItem] }  ログインした人は読める。書くのはサーバー
//   pairs/{pairId}.eventRegion  受け取る都道府県。ペアの人が書く (一覧のある都道府県だけ)
import 'busy_days.dart';
import 'models.dart';

/// イベントのジャンル。名前 (name) はサーバーの GENRES (firebase/functions/src/events/feed.ts) と同じ。
/// 並びは一覧の札に出す順。2026-12-11 に stage (観劇)・festival (祭り・マルシェ)・sports (スポーツ観戦) を足し、
/// music を「ライブ・コンサート」にした。
enum EventGenre {
  art,
  stage,
  music,
  festival,
  sports,
  nature,
  shopping,
  workshop,
  cafe,
  food;

  static EventGenre? tryParse(Object? name) =>
      values.where((g) => g.name == name).firstOrNull;

  /// 行きたい場所に入れるときのタグ。
  PlaceTag get placeTag => switch (this) {
    cafe || food => PlaceTag.food,
    shopping || festival => PlaceTag.shop,
    nature => PlaceTag.nature,
    art || stage || music || sports || workshop => PlaceTag.sightseeing,
  };
}

/// 一覧の 1 件。
class const EventItem({
  required final String id,
  required final String title,
  final EventGenre? genre,
  final String venueName = '',

  /// 会場の市区町村 (「江東区」)。
  final String? area,
  required final DateTime startsOn,
  required final DateTime endsOn,

  /// 会期の中の休みの日。
  final Set<DateTime> closedDates = const {},
  final String? hoursText,
  final String? priceText,
  final bool? requiresReservation,

  /// 公式のページ (http・https)。
  final String? url,
  final PlaceLocation? location,

  /// 一覧にはじめて入った日。分からなければ null (新着にしない)。
  final DateTime? addedOn,
}) {
  /// サーバーの一覧の 1 件を読む。名前・会期が読めなければ null (その 1 件だけ出さない)。
  static EventItem? tryParse(Object? json) {
    if (json is! Map) return null;
    final id = json['id'], title = json['title'];
    final startsOn = parseDayKey(json['startsOn']);
    final endsOn = parseDayKey(json['endsOn']);
    if (id is! String || title is! String || title.isEmpty) return null;
    if (startsOn == null || endsOn == null || endsOn.isBefore(startsOn)) {
      return null;
    }
    String? text(Object? v) => v is String && v.isNotEmpty ? v : null;
    final url = text(json['url']);
    return EventItem(
      id: id,
      title: title,
      genre: EventGenre.tryParse(json['genre']),
      venueName: text(json['venueName']) ?? '',
      area: text(json['area']),
      startsOn: startsOn,
      endsOn: endsOn,
      closedDates: busyDaysFromJson(json['closedDates']),
      hoursText: text(json['hoursText']),
      priceText: text(json['priceText']),
      requiresReservation: json['requiresReservation'] is bool
          ? json['requiresReservation'] as bool
          : null,
      // 開くのは http・https のページだけ (サーバーでも絞っている)
      url: url != null && RegExp(r'^https?://').hasMatch(url) ? url : null,
      location: PlaceLocation.tryParse(json['lat'], json['lng']),
      addedOn: parseDayKey(json['addedOn']),
    );
  }

  /// その日に開いているか (会期の中で、休みの日でない)。
  bool openOn(DateTime day) {
    final d = dateOnly(day);
    return !d.isBefore(startsOn) &&
        !d.isAfter(endsOn) &&
        !closedDates.contains(d);
  }

  /// 1 日だけのイベントか (「12月12日(土)だけ」と出す)。
  bool get oneDay => startsOn == endsOn;

  /// [today] にはまだ始まっていないか (行に会期の範囲「1月8日(金)〜1月30日(土)」を出す)。
  bool notStartedBy(DateTime today) => startsOn.isAfter(dateOnly(today));

  /// [month] (その月の 1 日) に、[today] より後で、1 日でも開いているか (休みの日だけではない)。
  bool openInMonth(DateTime month, DateTime today) {
    final t = dateOnly(today);
    var d = DateTime(month.year, month.month);
    final next = DateTime(month.year, month.month + 1);
    if (d.isBefore(t)) d = t;
    if (d.isBefore(startsOn)) d = startsOn;
    for (
      ;
      d.isBefore(next) && !d.isAfter(endsOn);
      d = DateTime(d.year, d.month, d.day + 1)
    ) {
      if (!closedDates.contains(d)) return true;
    }
    return false;
  }

  /// 新着か (きのうか今日、一覧に入った)。
  bool isNewOn(DateTime today) {
    final added = addedOn;
    if (added == null) return false;
    final t = dateOnly(today);
    return !added.isBefore(DateTime(t.year, t.month, t.day - 1));
  }
}

/// 都道府県のイベントの一覧。
class const EventFeed({
  required final String regionId,

  /// 都道府県の名前 (「東京都」)。
  required final String name,
  final String nameEn = '',
  final List<EventItem> events = const [],
}) {
  /// eventFeeds/{regionId} を読む。読めない 1 件は除く。
  static EventFeed fromJson(String regionId, Map<String, Object?> json) =>
      EventFeed(
        regionId: regionId,
        name: json['name'] is String ? json['name'] as String : regionId,
        nameEn: json['nameEn'] is String ? json['nameEn'] as String : '',
        events: [
          if (json['events'] case final List<Object?> list)
            for (final e in list) ?EventItem.tryParse(e),
        ],
      );

  /// 端末の言語で出す名前。
  String labelFor(String languageCode) =>
      languageCode == 'ja' || nameEn.isEmpty ? name : nameEn;
}

/// 受け取る都道府県の選択肢 (一覧のある都道府県)。
class const EventRegion({
  required final String id,
  required final String name,
  final String nameEn = '',
}) {
  String labelFor(String languageCode) =>
      languageCode == 'ja' || nameEn.isEmpty ? name : nameEn;
}

/// 今週末の土曜 (月〜土はその週の土曜、日曜は前の日)。サーバーの weekendSaturday と同じ。
DateTime weekendSaturday(DateTime today) {
  final d = dateOnly(today);
  // DateTime.weekday は月曜が 1、日曜が 7
  return d.weekday == DateTime.sunday
      ? DateTime(d.year, d.month, d.day - 1)
      : DateTime(d.year, d.month, d.day + DateTime.saturday - d.weekday);
}

/// 今週末の、今日より前でない日 (土曜と日曜。日曜に見たら日曜だけ)。
List<DateTime> remainingWeekend(DateTime today) {
  final sat = weekendSaturday(today);
  final t = dateOnly(today);
  return [
    sat,
    DateTime(sat.year, sat.month, sat.day + 1),
  ].where((d) => !d.isBefore(t)).toList();
}

/// 一覧の開催月の数 (今月・来月・再来月)。サーバーの FEED_MONTHS と同じ。
const eventMonthCount = 3;

/// 一覧の開催月の切り替え (各月の 1 日)。今月から [eventMonthCount] か月。
List<DateTime> eventMonths(DateTime today) => [
  for (var i = 0; i < eventMonthCount; i++)
    DateTime(today.year, today.month + i),
];

/// 今週末 (残りの土日のどちらか) に開いているか。
bool openThisWeekend(EventItem e, DateTime today) =>
    remainingWeekend(today).any(e.openOn);

/// 一覧に出す順と範囲。今週末に開いているもの → 新着 → 始まりが近い順 (始まっているものは終わりが近い順)。
/// [month] (その月の 1 日) を渡すと、その月に開いているものだけ。今週末を先にするのは今月だけ。
/// 今日より前に終わったものは出さない (一覧は毎時作り直すが、日をまたいだ直後に残っていることがある)。
List<EventItem> eventsFor(
  Iterable<EventItem> events,
  DateTime today, {
  DateTime? month,
  EventGenre? genre,
}) {
  final t = dateOnly(today);
  // 今週末を先にするのは今月 (と月を選ばないホーム) だけ。来月の一覧で、今週末も開いている長い展示を先頭にしない
  final weekendFirst =
      month == null || (month.year == t.year && month.month == t.month);
  int rank(EventItem e) => weekendFirst && openThisWeekend(e, today)
      ? 0
      : e.isNewOn(today)
      ? 1
      : 2;
  DateTime from(EventItem e) => e.startsOn.isAfter(t) ? e.startsOn : t;
  return [
    for (final e in events)
      if (!e.endsOn.isBefore(t) &&
          (genre == null || e.genre == genre) &&
          (month == null || e.openInMonth(month, today)))
        e,
  ]..sort(
    (a, b) => switch (rank(a).compareTo(rank(b))) {
      0 => switch (from(a).compareTo(from(b))) {
        0 => switch (a.endsOn.compareTo(b.endsOn)) {
          0 => a.id.compareTo(b.id),
          final c => c,
        },
        final c => c,
      },
      final c => c,
    },
  );
}

/// ホームの節に出す数。
const homeEventCount = 3;

/// ホームの節に出すもの。今週末に開いているものを先に、足りなければ始まりが近いもので埋める (並びは [eventsFor])。
List<EventItem> homeEvents(Iterable<EventItem> events, DateTime today) =>
    eventsFor(events, today).take(homeEventCount).toList();

/// 行きたい場所に入れたイベントの ID。
Set<String> savedEventIds(Iterable<Place> places) => {
  for (final p in places) ?p.eventId,
};

/// イベントを行きたい場所にする。名前はイベント名、位置と地域は会場、保存元のページは公式ページ、住所の欄は会場の名前。
Place placeFromEvent(
  EventItem e, {
  required String regionName,
  required String id,
  required String addedBy,
  required DateTime now,
}) => Place(
  id: id,
  name: e.title,
  tag: e.genre?.placeTag,
  addedBy: addedBy,
  createdAt: now,
  updatedAt: now,
  url: e.url ?? '',
  address: e.venueName,
  location: e.location,
  area: PlaceArea(prefecture: regionName, city: e.area ?? ''),
  eventId: e.id,
  startsOn: e.startsOn,
  endsOn: e.endsOn,
);
