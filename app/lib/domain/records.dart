// おでかけの記録 (行った都道府県・市区町村のぬりつぶしと、年の記録)。docs/DESIGN.md の「09 おでかけの記録」。
// 新しいデータは保存しない。思い出と、過ぎた予定から、表示するときに計算する。文言は画面で作る (ここは言語を知らない)。
import 'models.dart';

/// 都道府県。[col]・[row] はタイル地図 (13 列 × 11 行) の位置。
class const Prefecture({
  /// JIS の都道府県コード (1 北海道 〜 47 沖縄)。
  required final int code,
  required final String name,
  required final String nameEn,
  required final int col,
  required final int row,
});

/// タイル地図の大きさ。
const prefectureMapColumns = 13;
const prefectureMapRows = 11;

/// 47 都道府県 (コードの順)。タイルの位置は、形よりも隣り合いが分かることを優先した、およその位置。
const prefectures = <Prefecture>[
  Prefecture(code: 1, name: '北海道', nameEn: 'Hokkaido', col: 12, row: 0),
  Prefecture(code: 2, name: '青森県', nameEn: 'Aomori', col: 12, row: 1),
  Prefecture(code: 3, name: '岩手県', nameEn: 'Iwate', col: 12, row: 2),
  Prefecture(code: 4, name: '宮城県', nameEn: 'Miyagi', col: 12, row: 3),
  Prefecture(code: 5, name: '秋田県', nameEn: 'Akita', col: 11, row: 2),
  Prefecture(code: 6, name: '山形県', nameEn: 'Yamagata', col: 11, row: 3),
  Prefecture(code: 7, name: '福島県', nameEn: 'Fukushima', col: 11, row: 4),
  Prefecture(code: 8, name: '茨城県', nameEn: 'Ibaraki', col: 12, row: 5),
  Prefecture(code: 9, name: '栃木県', nameEn: 'Tochigi', col: 11, row: 5),
  Prefecture(code: 10, name: '群馬県', nameEn: 'Gunma', col: 10, row: 5),
  Prefecture(code: 11, name: '埼玉県', nameEn: 'Saitama', col: 10, row: 6),
  Prefecture(code: 12, name: '千葉県', nameEn: 'Chiba', col: 11, row: 7),
  Prefecture(code: 13, name: '東京都', nameEn: 'Tokyo', col: 10, row: 7),
  Prefecture(code: 14, name: '神奈川県', nameEn: 'Kanagawa', col: 9, row: 7),
  Prefecture(code: 15, name: '新潟県', nameEn: 'Niigata', col: 10, row: 4),
  Prefecture(code: 16, name: '富山県', nameEn: 'Toyama', col: 9, row: 4),
  Prefecture(code: 17, name: '石川県', nameEn: 'Ishikawa', col: 8, row: 4),
  Prefecture(code: 18, name: '福井県', nameEn: 'Fukui', col: 7, row: 5),
  Prefecture(code: 19, name: '山梨県', nameEn: 'Yamanashi', col: 9, row: 6),
  Prefecture(code: 20, name: '長野県', nameEn: 'Nagano', col: 9, row: 5),
  Prefecture(code: 21, name: '岐阜県', nameEn: 'Gifu', col: 8, row: 5),
  Prefecture(code: 22, name: '静岡県', nameEn: 'Shizuoka', col: 8, row: 7),
  Prefecture(code: 23, name: '愛知県', nameEn: 'Aichi', col: 8, row: 6),
  Prefecture(code: 24, name: '三重県', nameEn: 'Mie', col: 7, row: 7),
  Prefecture(code: 25, name: '滋賀県', nameEn: 'Shiga', col: 7, row: 6),
  Prefecture(code: 26, name: '京都府', nameEn: 'Kyoto', col: 6, row: 6),
  Prefecture(code: 27, name: '大阪府', nameEn: 'Osaka', col: 5, row: 7),
  Prefecture(code: 28, name: '兵庫県', nameEn: 'Hyogo', col: 5, row: 6),
  Prefecture(code: 29, name: '奈良県', nameEn: 'Nara', col: 6, row: 7),
  Prefecture(code: 30, name: '和歌山県', nameEn: 'Wakayama', col: 6, row: 8),
  Prefecture(code: 31, name: '鳥取県', nameEn: 'Tottori', col: 4, row: 6),
  Prefecture(code: 32, name: '島根県', nameEn: 'Shimane', col: 3, row: 6),
  Prefecture(code: 33, name: '岡山県', nameEn: 'Okayama', col: 4, row: 7),
  Prefecture(code: 34, name: '広島県', nameEn: 'Hiroshima', col: 3, row: 7),
  Prefecture(code: 35, name: '山口県', nameEn: 'Yamaguchi', col: 2, row: 7),
  Prefecture(code: 36, name: '徳島県', nameEn: 'Tokushima', col: 4, row: 9),
  Prefecture(code: 37, name: '香川県', nameEn: 'Kagawa', col: 4, row: 8),
  Prefecture(code: 38, name: '愛媛県', nameEn: 'Ehime', col: 3, row: 8),
  Prefecture(code: 39, name: '高知県', nameEn: 'Kochi', col: 3, row: 9),
  Prefecture(code: 40, name: '福岡県', nameEn: 'Fukuoka', col: 1, row: 7),
  Prefecture(code: 41, name: '佐賀県', nameEn: 'Saga', col: 0, row: 8),
  Prefecture(code: 42, name: '長崎県', nameEn: 'Nagasaki', col: 0, row: 9),
  Prefecture(code: 43, name: '熊本県', nameEn: 'Kumamoto', col: 1, row: 8),
  Prefecture(code: 44, name: '大分県', nameEn: 'Oita', col: 2, row: 8),
  Prefecture(code: 45, name: '宮崎県', nameEn: 'Miyazaki', col: 2, row: 9),
  Prefecture(code: 46, name: '鹿児島県', nameEn: 'Kagoshima', col: 1, row: 9),
  Prefecture(code: 47, name: '沖縄県', nameEn: 'Okinawa', col: 0, row: 10),
];

/// 比べるための形。英字は小文字にし、長音の記号 (ō など) を外し、英字だけを残す。
String _key(String s) {
  const plain = {
    'ā': 'a',
    'ī': 'i',
    'ū': 'u',
    'ē': 'e',
    'ō': 'o',
    'ô': 'o',
    'û': 'u',
  };
  final lower = s.trim().toLowerCase();
  final b = StringBuffer();
  for (final ch in lower.split('')) {
    b.write(plain[ch] ?? ch);
  }
  return b.toString();
}

final Map<String, Prefecture> _byKey = () {
  final map = <String, Prefecture>{};
  for (final p in prefectures) {
    map[p.name] = p;
    // 「都」「府」「県」のない書き方 (「東京」「大阪」)。北海道はそのまま
    if (p.code != 1) map[p.name.substring(0, p.name.length - 1)] = p;
    map[_key(p.nameEn)] = p;
  }
  return map;
}();

/// 端末の住所検索が返す都道府県の名前 (「東京都」「東京」「Tokyo」「Tōkyō-to」「Osaka Prefecture」) から都道府県を出す。
/// 日本の外 (「ソウル特別市」「Hawaii」) や読めない名前は null。
Prefecture? prefectureOf(String raw) {
  final s = raw.trim();
  if (_byKey[s] case final p?) return p;
  var k = _key(s);
  for (final suffix in [' prefecture', ' metropolis']) {
    if (k.endsWith(suffix)) k = k.substring(0, k.length - suffix.length);
  }
  for (final suffix in ['-to', '-fu', '-ken', ' to', ' fu', ' ken']) {
    if (k.endsWith(suffix)) {
      k = k.substring(0, k.length - suffix.length);
      break;
    }
  }
  return _byKey[k.replaceAll(RegExp('[^a-z]'), '')];
}

/// 行ったおでかけ 1 回。思い出か、過ぎた予定 (思い出にしていないもの)。
class const Outing({
  required final DateTime date,
  required final DateTime lastDay,

  /// 行った場所 (消えた場所は入れない)。
  required final List<Place> places,
  final Memory? memory,
  final Plan? plan,
}) {
  int get photoCount => memory?.photos.length ?? 0;

  /// 予定か思い出の題。
  String get title => memory?.title ?? plan?.title ?? '';
}

/// 行ったおでかけ (日付の古い順)。思い出はすべて。予定は、最後の日が過ぎて「行かなかった」でなく、
/// まだ思い出にしていないもの (思い出があれば、思い出の方で数える)。
List<Outing> outings({
  required Iterable<Memory> memories,
  required Iterable<Plan> plans,
  required Iterable<Place> places,
  required DateTime today,
}) {
  final placeById = {for (final p in places) p.id: p};
  List<Place> placesOf(List<String> ids) => [
    for (final id in ids) ?placeById[id],
  ];
  final remembered = {for (final m in memories) ?m.planId};
  return [
    for (final m in memories)
      Outing(
        date: m.date,
        lastDay: m.lastDay,
        places: placesOf(m.placeIds),
        memory: m,
      ),
    for (final p in plans)
      if (!p.skipped && p.endedBefore(today) && !remembered.contains(p.id))
        Outing(
          date: p.date,
          lastDay: p.lastDay,
          places: placesOf(p.placeIds),
          plan: p,
        ),
  ]..sort((a, b) => a.date.compareTo(b.date));
}

/// おでかけのある年 (新しい順)。年をまたいだおでかけは、どちらの年にも入れる。
List<int> outingYears(Iterable<Outing> all) => ({
  for (final o in all)
    for (var y = o.date.year; y <= o.lastDay.year; y++) y,
}.toList()..sort((a, b) => b.compareTo(a)));

/// 都道府県ごとの市区町村 (地域の一覧に出すもの)。
class const AreaGroup({
  /// 47 都道府県のどれか。日本の外などは null で、[name] に住所検索の名前をそのまま入れる。
  required final Prefecture? prefecture,
  required final String name,

  /// 行った市区町村 (並びは名前の順)。
  required final List<String> cities,
});

/// おでかけの記録。[year] が null ならこれまでのすべて。
class const OutingRecord({
  required final int? year,
  required final int outingCount,

  /// おでかけした日の数 (何日も続くおでかけは日ごとに数え、同じ日は 1 回)。
  required final int dayCount,
  required final int photoCount,

  /// 行った都道府県のコード。
  required final Set<int> prefectureCodes,

  /// この年にはじめて行った都道府県のコード ([year] があるときだけ)。
  required final Set<int> newPrefectureCodes,

  /// 都道府県ごとの市区町村 (47 都道府県のコードの順。日本の外などは最後に名前の順)。
  required final List<AreaGroup> areas,

  /// 月ごとのおでかけの数 (1 月から 12 個。[year] があるときだけ)。
  required final List<int> monthCounts,

  /// 行った場所のタグごとの、おでかけの数 (多い順)。
  required final List<(PlaceTag, int)> tags,

  /// 最初と最後のおでかけ。
  required final Outing? first,
  required final Outing? last,

  /// 写真がいちばん多い思い出 (写真がなければ null)。
  required final Memory? mostPhotos,
}) {
  int get cityCount => areas.fold(0, (n, a) => n + a.cities.length);
}

bool _inYear(Outing o, int year) =>
    o.date.year <= year && year <= o.lastDay.year;

/// [all] (古い順) から、[year] の記録を作る。
OutingRecord outingRecord(List<Outing> all, {int? year}) {
  final list = [
    for (final o in all)
      if (year == null || _inYear(o, year)) o,
  ];
  final days = <DateTime>{};
  final months = List.filled(12, 0);
  final codes = <int>{};
  final cities = <String, Set<String>>{};
  final prefectureByName = <String, Prefecture?>{};
  final tagCounts = <PlaceTag, int>{};
  Memory? most;
  for (final o in list) {
    for (
      var d = o.date;
      !d.isAfter(o.lastDay);
      d = DateTime(d.year, d.month, d.day + 1)
    ) {
      if (year == null || d.year == year) days.add(d);
    }
    if (year != null) {
      final start = o.date.year == year ? o.date : DateTime(year);
      months[start.month - 1]++;
    }
    for (final tag in {for (final p in o.places) ?p.tag}) {
      tagCounts[tag] = (tagCounts[tag] ?? 0) + 1;
    }
    for (final place in o.places) {
      final area = place.area;
      if (area == null) continue;
      final pref = prefectureOf(area.prefecture);
      if (pref != null) codes.add(pref.code);
      final name = pref?.name ?? area.prefecture.trim();
      prefectureByName[name] = pref;
      final group = cities.putIfAbsent(name, () => <String>{});
      if (area.city.trim().isNotEmpty) group.add(area.city.trim());
    }
    if (o.memory case final m? when m.photos.isNotEmpty) {
      if (most == null || m.photos.length > most.photos.length) most = m;
    }
  }
  // この年にはじめて行った都道府県: それより前の年のおでかけで行っていないもの
  final before = <int>{};
  if (year != null) {
    for (final o in all) {
      if (o.date.year >= year) continue;
      for (final p in o.places) {
        if (p.area case final a?) {
          if (prefectureOf(a.prefecture) case final pref?) {
            before.add(pref.code);
          }
        }
      }
    }
  }
  final areas =
      [
        for (final MapEntry(:key, :value) in cities.entries)
          AreaGroup(
            prefecture: prefectureByName[key],
            name: key,
            cities: value.toList()..sort(),
          ),
      ]..sort((a, b) {
        final ca = a.prefecture?.code ?? 99, cb = b.prefecture?.code ?? 99;
        return ca != cb ? ca.compareTo(cb) : a.name.compareTo(b.name);
      });
  final tags =
      [for (final MapEntry(:key, :value) in tagCounts.entries) (key, value)]
        ..sort(
          (a, b) => b.$2 != a.$2
              ? b.$2.compareTo(a.$2)
              : a.$1.index.compareTo(b.$1.index),
        );
  return OutingRecord(
    year: year,
    outingCount: list.length,
    dayCount: days.length,
    photoCount: list.fold(0, (n, o) => n + o.photoCount),
    prefectureCodes: codes,
    newPrefectureCodes: year == null ? const {} : codes.difference(before),
    areas: areas,
    monthCounts: year == null ? const [] : months,
    tags: tags,
    first: list.firstOrNull,
    last: list.lastOrNull,
    mostPhotos: most,
  );
}

/// ホームに年の記録を出す時期か。12 月 15 日から翌年 1 月 31 日まで、出すのはその年 (1 月なら前の年)。
/// その年におでかけがなければ null。
int? yearInReviewToShow(Iterable<Outing> all, DateTime today) {
  final int year;
  if (today.month == 12 && today.day >= 15) {
    year = today.year;
  } else if (today.month == 1) {
    year = today.year - 1;
  } else {
    return null;
  }
  return all.any((o) => _inYear(o, year)) ? year : null;
}
