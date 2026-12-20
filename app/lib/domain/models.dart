// アプリのデータ。設計書の 3 つの柱 (行きたい場所・予定・思い出) とペア。
// JSON の項目名は保存データの形 (firebase/firestore.rules と合わせる)。
import 'day_keys.dart';

/// 日付だけを扱う (時刻は 0 時にそろえる)。予定・記念日・思い出の日付に使う。
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// 日付を `yyyy-MM-dd` の文字列にする。保存データの日付の形 (端末の中・Firestore で同じ)。
String ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// 一覧から作った ID の表 (一覧は作ったあと変えないので、一覧ごとに覚えておける)。
final _placeIndex = Expando<Map<String, Place>>();
final _memoryIndex = Expando<Map<String, Memory>>();
final _planIndex = Expando<Map<String, Plan>>();

Map<String, T> _index<T>(List<T> items, String Function(T) id) => {
  for (final x in items) id(x): x,
};

DateTime _parseYmd(String s) {
  final [y, m, d] = s.split('-').map(int.parse).toList();
  return DateTime(y, m, d);
}

/// 文字列の配列を読む。文字列でないものは捨てる。
/// 場所の ID・写真のパスは相手も書ける値で、ルールでは配列の中身の型までは確かめられない
/// (アプリを通さずに書かれた 1 つの値で、画面が落ちないように。docs/security.md)。
List<String> _strings(Object? v) => switch (v) {
  final List<Object?> l => l.whereType<String>().toList(),
  _ => const [],
};

/// 作った時刻・直した時刻を読む。端末の中の JSON は ISO 8601 の文字列、Firestore からは DateTime
/// (Timestamp を置き換えたもの。data/firestore_app_repository.dart) で届く。
DateTime _parseTime(Object? v) => switch (v) {
  final String s => DateTime.parse(s),
  final DateTime d => d,
  _ => throw FormatException('時刻として読めない: $v'),
};

/// 行きたい場所のタグ (ご飯・お店・観光・自然・旅行)。名前 (name) を保存データに書く。
/// 表示名は画面の側で、端末の言語に合わせて作る (ui/l10n.dart)。
/// タグは任意 (場所の [Place.tag] が null ならタグなし)。「その他」は置かない (docs/DESIGN.md「03 保存シート: 見た目」)。
enum PlaceTag {
  food,
  shop,
  sightseeing,
  nature,
  trip;

  /// 保存データの名前から読む。ない・知らない名前は null (タグなし)。
  static PlaceTag? fromName(String? name) {
    for (final t in values) {
      if (t.name == name) return t;
    }
    return null;
  }
}

/// 招待コードが使える期間 (発行してから)。過ぎたら発行し直す。
/// サーバーの判定 (firebase/functions/src/join.ts の INVITE_TTL_MS) と合わせる。
const inviteCodeLifetime = Duration(hours: 24);

/// ふたり。members は 1 人 (相手が未参加) か 2 人。
class const Pair({
  required final String id,
  required final List<String> members,

  /// uid → 表示名。
  required final Map<String, String> names,

  /// 付き合った日。記念日はここから表示のときに計算する (データとして持たない)。
  /// はじめは入れない (設定であとから入れる)。入れるまでは null で、付き合った日からの記念日は出さない。
  final DateTime? startedOn,

  /// 相手に送る招待コード。
  required final String inviteCode,

  /// 招待コードを発行した時刻。[inviteCodeLifetime] のあいだ使える。
  /// 時刻が決まっていなければ null。
  final DateTime? inviteIssuedAt,

  /// ペアを解除した時刻。解除していなければ null。ここから 30 日後にデータを消す (retention.dart)。
  final DateTime? unpairedAt,

  /// 解除した人の uid。解除は一方だけでできる (相手の承認は要らない)。
  final String? unpairedBy,

  /// イベントの一覧を受け取る都道府県 (eventFeeds の regionId)。受け取っていなければ null
  /// (docs/DESIGN.md「イベント」)。Firebase につないだ版だけで使う。
  final String? eventRegion,
}) {
  bool get isComplete => members.length >= 2;

  bool get isUnpaired => unpairedAt != null;

  /// 招待コードが使えなくなる時刻。発行した時刻が分からなければ null。
  DateTime? get inviteExpiresAt => inviteIssuedAt?.add(inviteCodeLifetime);

  /// [now] の時点で、招待コードの期限が切れているか (発行した時刻が分からなければ、切れているとみなす)。
  bool inviteExpired(DateTime now) =>
      inviteExpiresAt == null || !now.isBefore(inviteExpiresAt!);

  String? partnerOf(String uid) {
    for (final m in members) {
      if (m != uid) return m;
    }
    return null;
  }

  Pair copyWith({
    List<String>? members,
    Map<String, String>? names,
    DateTime? startedOn,
    String? inviteCode,
    DateTime? inviteIssuedAt,
  }) => Pair(
    id: id,
    members: members ?? this.members,
    names: names ?? this.names,
    startedOn: startedOn ?? this.startedOn,
    inviteCode: inviteCode ?? this.inviteCode,
    inviteIssuedAt: inviteIssuedAt ?? this.inviteIssuedAt,
    unpairedAt: unpairedAt,
    unpairedBy: unpairedBy,
    eventRegion: eventRegion,
  );

  /// by が at に解除したペア。
  Pair unpair({required String by, required DateTime at}) => Pair(
    id: id,
    members: members,
    names: names,
    startedOn: startedOn,
    inviteCode: inviteCode,
    inviteIssuedAt: inviteIssuedAt,
    unpairedAt: at,
    unpairedBy: by,
    eventRegion: eventRegion,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'members': members,
    'names': names,
    if (startedOn case final day?) 'startedOn': ymd(day),
    'inviteCode': inviteCode,
    if (inviteIssuedAt case final at?) 'inviteIssuedAt': at.toIso8601String(),
    // 解除していなければ書かない (Firestore では、項目がないペアは定期削除の検索に出てこない)
    if (unpairedAt case final at?) 'unpairedAt': at.toIso8601String(),
    'unpairedBy': ?unpairedBy,
    'eventRegion': ?eventRegion,
  };

  factory fromJson(Map<String, Object?> j) => Pair(
    id: j['id']! as String,
    members: (j['members']! as List<Object?>).cast<String>(),
    names: (j['names'] as Map<String, Object?>? ?? const {}).map(
      (k, v) => MapEntry(k, v! as String),
    ),
    startedOn: switch (j['startedOn']) {
      final String s => _parseYmd(s),
      _ => null,
    },
    inviteCode: j['inviteCode'] as String? ?? '',
    inviteIssuedAt: switch (j['inviteIssuedAt']) {
      final String s => DateTime.parse(s),
      final DateTime d => d,
      _ => null,
    },
    // 解除していなければ項目がない (null)。端末の中の JSON は ISO 8601 の文字列、Firestore からは DateTime (Timestamp を置き換えたもの) で届く
    unpairedAt: switch (j['unpairedAt']) {
      final String s => DateTime.parse(s),
      final DateTime d => d,
      _ => null,
    },
    unpairedBy: j['unpairedBy'] as String?,
    eventRegion: j['eventRegion'] is String ? j['eventRegion'] as String : null,
  );
}

/// 行きたい場所。
class const Place({
  required final String id,
  required final String name,

  /// タグ (任意)。なければ null。
  final PlaceTag? tag,
  required final String addedBy,

  /// 作った時刻と直した時刻。Firestore ではサーバーの時刻 (Timestamp) で書く。
  required final DateTime createdAt,
  required final DateTime updatedAt,

  /// 共有元の URL (Instagram・Google マップなど)。
  final String url = '',
  final String address = '',

  /// 地図に置く位置。共有元の URL から読み取るか、地図で決める。わからなければ null (地図には出ない)。
  final PlaceLocation? location,

  /// 位置のある都道府県・市区町村 (地域で絞り込むため)。位置が決まったときに端末の住所検索で出す。
  /// 位置がない・まだ出せていなければ null (docs/DESIGN.md「04 行きたい: 探す・絞り込む・並べ替える」)。
  final PlaceArea? area,

  /// イベントの一覧から入れたなら、そのイベントの ID (同じイベントを 2 回入れないため)。
  final String? eventId,

  /// イベントの会期の始まり。「この日行く」の候補をこの日から出し、始まる前は会期の範囲を出す (2026-12-11)。
  final DateTime? startsOn,

  /// イベントの会期の終わり。過ぎたら「行きたい」から外し、「すべて」で「会期終了」を付ける (docs/DESIGN.md「イベント」)。
  final DateTime? endsOn,
}) {
  /// 会期が終わったか ([today] より前に終わった)。会期のない場所は終わらない。
  bool endedBy(DateTime today) =>
      endsOn != null && endsOn!.isBefore(dateOnly(today));

  /// [day] が会期の中か。会期のない場所は、いつでも中。
  bool openOn(DateTime day) {
    final d = dateOnly(day);
    return (startsOn == null || !d.isBefore(startsOn!)) &&
        (endsOn == null || !d.isAfter(endsOn!));
  }

  Place copyWith({
    String? name,
    PlaceTag? tag,
    bool clearTag = false,
    DateTime? updatedAt,
    String? url,
    String? address,
    PlaceLocation? location,
    bool clearLocation = false,
    PlaceArea? area,
    bool clearArea = false,
  }) => Place(
    id: id,
    name: name ?? this.name,
    tag: clearTag ? null : tag ?? this.tag,
    addedBy: addedBy,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    url: url ?? this.url,
    address: address ?? this.address,
    location: clearLocation ? null : location ?? this.location,
    area: clearArea ? null : area ?? this.area,
    eventId: eventId,
    startsOn: startsOn,
    endsOn: endsOn,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    // タグがないときも null を書く (書き換えでタグを外せるように)
    'tag': tag?.name,
    'addedBy': addedBy,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'url': url,
    'address': address,
    // 位置がないときも null を書く (書き換えで位置を消せるように)
    'lat': location?.lat,
    'lng': location?.lng,
    'area': area?.toJson(),
    // イベントから入れた場所だけにある
    'eventId': ?eventId,
    if (startsOn case final day?) 'startsOn': ymd(day),
    if (endsOn case final day?) 'endsOn': ymd(day),
  };

  factory fromJson(Map<String, Object?> j) => Place(
    id: j['id']! as String,
    name: j['name']! as String,
    tag: PlaceTag.fromName(j['tag'] as String?),
    addedBy: j['addedBy'] as String? ?? '',
    createdAt: _parseTime(j['createdAt']),
    updatedAt: _parseTime(j['updatedAt']),
    url: j['url'] as String? ?? '',
    address: j['address'] as String? ?? '',
    location: PlaceLocation.tryParse(j['lat'], j['lng']),
    area: PlaceArea.tryParse(j['area']),
    eventId: j['eventId'] is String ? j['eventId'] as String : null,
    startsOn: parseDayKey(j['startsOn']),
    endsOn: parseDayKey(j['endsOn']),
  );
}

/// 行きたい場所の地域 (都道府県と市区町村)。市区町村が分からなければ空。
class const PlaceArea({
  required final String prefecture,
  final String city = '',
}) {
  Map<String, Object?> toJson() => {'prefecture': prefecture, 'city': city};

  /// 保存データを読む。都道府県がなければ null。
  static PlaceArea? tryParse(Object? json) {
    if (json is! Map) return null;
    final prefecture = json['prefecture'];
    if (prefecture is! String || prefecture.isEmpty) return null;
    final city = json['city'];
    return PlaceArea(prefecture: prefecture, city: city is String ? city : '');
  }

  /// 一覧・検索に出す名前 (「神奈川県 鎌倉市」)。
  String get label => city.isEmpty ? prefecture : '$prefecture $city';

  @override
  bool operator ==(Object other) =>
      other is PlaceArea &&
      other.prefecture == prefecture &&
      other.city == city;

  @override
  int get hashCode => Object.hash(prefecture, city);

  @override
  String toString() => 'PlaceArea($label)';
}

/// 緯度経度。
class const PlaceLocation(final double lat, final double lng) {
  /// 緯度経度として正しければ PlaceLocation、そうでなければ null (保存データ・関数の返り値を読むとき)。
  static PlaceLocation? tryParse(Object? lat, Object? lng) {
    if (lat is! num || lng is! num) return null;
    final la = lat.toDouble(), ln = lng.toDouble();
    if (!la.isFinite || !ln.isFinite || la.abs() > 90 || ln.abs() > 180) {
      return null;
    }
    return PlaceLocation(la, ln);
  }

  @override
  bool operator ==(Object other) =>
      other is PlaceLocation && other.lat == lat && other.lng == lng;

  @override
  int get hashCode => Object.hash(lat, lng);

  @override
  String toString() => 'PlaceLocation($lat, $lng)';
}

/// "HH:mm" (00:00〜23:59) の形か。
bool isTimeOfDay(String s) =>
    RegExp(r'^([01][0-9]|2[0-3]):[0-5][0-9]$').hasMatch(s);

/// 予定。ふつうはふたりの予定 (おでかけ)。[owner] があれば、その人の個人の予定 (2026-12-17)。
class const Plan({
  required final String id,
  required final String title,
  required final DateTime date,
  required final String createdBy,

  /// 作った時刻と直した時刻。Firestore ではサーバーの時刻 (Timestamp) で書く。
  required final DateTime createdAt,
  required final DateTime updatedAt,

  /// 開始時刻 ("HH:mm")。なくてもよい (その日のいつか)。
  final String? startTime,

  /// 行く場所 (行きたい場所の id、選んだ順)。1 回のおでかけで何か所も回れるので、複数持てる。
  final List<String> placeIds = const [],
  final String address = '',

  /// 終わりの日 (旅行など何日も続く予定)。渡さなければ [date] の 1 日だけ。保存データには必ず書く。
  final DateTime? endDate,

  /// 「行かなかった」(中止になった・行かなかった予定)。ふたりで共有する (2026-12-16。前は押した端末だけの記録)。
  /// 行った日に数えず、「思い出にする？」も出さない。行かなかったときだけ書く。
  final bool skipped = false,

  /// 個人の予定の持ち主 (ペアのどちらかの uid)。null ならふたりの予定。
  /// 個人の予定は相手にも見えるが、直せる・消せるのは持ち主だけ (firestore.rules の plans)。
  /// おでかけには数えない (次のおでかけ・思い出にする？・行きたい場所の「行く予定」・通知に出さない)。
  final String? owner,

  /// メモ (持ち物・待ち合わせなど。[maxPlanMemoLength] 文字まで)。ふたりで共有する。空ならなし (保存データに書かない)。
  /// 2026-12-20。
  final String memo = '',
}) {
  /// 個人の予定か。
  bool get personal => owner != null;

  /// [uid] の人が直せる・消せるか (ふたりの予定はどちらも、個人の予定は持ち主だけ)。
  bool editableBy(String uid) => owner == null || owner == uid;

  /// 「行かなかった」を [value] にした予定。
  Plan withSkipped(bool value) => Plan(
    id: id,
    title: title,
    date: date,
    endDate: endDate,
    startTime: startTime,
    createdBy: createdBy,
    createdAt: createdAt,
    updatedAt: updatedAt,
    placeIds: placeIds,
    address: address,
    skipped: value,
    owner: owner,
    memo: memo,
  );

  /// 最初の場所 (住所・写真の候補の位置に使う)。保存データには書かない。
  String? get firstPlaceId => placeIds.firstOrNull;

  /// 予定の最後の日 (1 日の予定は [date])。
  DateTime get lastDay => endDate ?? date;

  /// 何日も続く予定か。
  bool get multiDay => lastDay != date;

  /// 何日間か (1 日の予定は 1)。
  int get dayCount => planDayCount(date, lastDay);

  /// 予定の日 (初日から最後の日まで)。
  List<DateTime> get days => [
    for (var i = 0; i < dayCount; i++)
      DateTime(date.year, date.month, date.day + i),
  ];

  /// その日が予定の期間に入るか。
  bool covers(DateTime day) {
    final d = dateOnly(day);
    return !d.isBefore(date) && !d.isAfter(lastDay);
  }

  /// その日より前に終わった予定か (最後の日が [today] より前)。
  bool endedBefore(DateTime today) => lastDay.isBefore(dateOnly(today));

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'date': ymd(date),
    'createdBy': createdBy,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'placeIds': placeIds,
    'address': address,
    'startTime': ?startTime,
    'endDate': ymd(lastDay),
    if (skipped) 'skipped': true,
    'owner': ?owner,
    if (memo.isNotEmpty) 'memo': memo,
  };

  factory fromJson(Map<String, Object?> j) => Plan(
    id: j['id']! as String,
    title: j['title']! as String,
    date: _parseYmd(j['date']! as String),
    createdBy: j['createdBy'] as String? ?? '',
    createdAt: _parseTime(j['createdAt']),
    updatedAt: _parseTime(j['updatedAt']),
    placeIds: _strings(j['placeIds']),
    address: j['address'] as String? ?? '',
    startTime: switch (j['startTime']) {
      final String t when isTimeOfDay(t) => t,
      _ => null,
    },
    endDate: _parseYmd(j['endDate']! as String),
    skipped: j['skipped'] == true,
    owner: switch (j['owner']) {
      final String o when o.isNotEmpty => o,
      _ => null,
    },
    memo: j['memo'] as String? ?? '',
  );
}

/// 予定のメモの長さの上限 (firestore.rules の plans と同じ)。
const maxPlanMemoLength = 1000;

/// 何日も続く予定の、いちばん長い日数 (firestore.rules の plans と同じ)。
const maxPlanDays = 14;

/// 初日から最後の日までの日数 (同じ日なら 1)。夏時間の端末でもずれないよう、UTC の日で数える。
int planDayCount(DateTime first, DateTime last) =>
    DateTime.utc(
      last.year,
      last.month,
      last.day,
    ).difference(DateTime.utc(first.year, first.month, first.day)).inDays +
    1;

/// 1 つの思い出に置ける写真の枚数の上限 (firestore.rules の memories と同じ)。
/// 超えると書き込みがまるごと断られるので、写真を選ぶところで残りの枚数までにする。
const maxMemoryPhotos = 500;

/// 思い出。予定から作るか、単独で作る。
class const Memory({
  required final String id,
  required final String title,
  required final DateTime date,
  required final String createdBy,

  /// 作った時刻と直した時刻。Firestore ではサーバーの時刻 (Timestamp) で書く。
  required final DateTime createdAt,
  required final DateTime updatedAt,
  final String? planId,

  /// 行った場所 (行きたい場所の id)。1 回のお出かけで何か所も回れるので、複数持てる。
  final List<String> placeIds = const [],

  /// 写真。アプリのフォルダからの相対パス (iOS は更新でコンテナのパスが変わるので、絶対パスを持たない)。
  final List<String> photos = const [],

  /// 最後の日 (旅行など何日も続いたお出かけ)。渡さなければ [date] の 1 日だけ。保存データには必ず書く
  /// (2026-12-16 に足した。それより前の思い出は、移行で date と同じ日を書いた)。
  final DateTime? endDate,
}) {
  /// 思い出の最後の日 (1 日の思い出は [date])。
  DateTime get lastDay => endDate ?? date;

  /// 何日も続いたお出かけか。
  bool get multiDay => lastDay != date;

  /// 何日間か (1 日の思い出は 1)。
  int get dayCount => planDayCount(date, lastDay);

  /// 思い出の日 (初日から最後の日まで)。
  List<DateTime> get days => [
    for (var i = 0; i < dayCount; i++)
      DateTime(date.year, date.month, date.day + i),
  ];

  /// その日が思い出の期間に入るか。
  bool covers(DateTime day) {
    final d = dateOnly(day);
    return !d.isBefore(date) && !d.isAfter(lastDay);
  }

  /// 写真だけを替えた思い出。
  Memory withPhotos(List<String> photos, {DateTime? updatedAt}) => Memory(
    id: id,
    title: title,
    date: date,
    endDate: endDate,
    createdBy: createdBy,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    planId: planId,
    placeIds: placeIds,
    photos: photos,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'date': ymd(date),
    'createdBy': createdBy,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'planId': planId,
    'placeIds': placeIds,
    'photos': photos,
    'endDate': ymd(lastDay),
  };

  factory fromJson(Map<String, Object?> j) => Memory(
    id: j['id']! as String,
    title: j['title']! as String,
    date: _parseYmd(j['date']! as String),
    createdBy: j['createdBy'] as String? ?? '',
    createdAt: _parseTime(j['createdAt']),
    updatedAt: _parseTime(j['updatedAt']),
    planId: j['planId'] as String?,
    placeIds: _strings(j['placeIds']),
    photos: _strings(j['photos']),
    // 古い版のアプリが作った思い出には、まだないことがある (1 日の思い出として読む)
    endDate: switch (j['endDate']) {
      final String d => _parseYmd(d),
      _ => null,
    },
  );
}

/// 今日の質問への答え (domain/questions.dart)。書き直しはしない
/// (相手に見せたあとで書き換えられないように。firestore.rules も書き直しを拒む)。
class const Answer({
  required final String questionId,

  /// 答えた人。
  required final String uid,
  required final String text,
  required final DateTime answeredAt,
}) {
  /// 答えの上限の文字数。firestore.rules と合わせる。
  static const maxLength = 200;

  Map<String, Object?> toJson() => {
    'questionId': questionId,
    'uid': uid,
    'text': text,
    'answeredAt': answeredAt.toIso8601String(),
  };

  factory fromJson(Map<String, Object?> j) => Answer(
    questionId: j['questionId']! as String,
    uid: j['uid']! as String,
    text: j['text'] as String? ?? '',
    answeredAt: DateTime.parse(j['answeredAt']! as String),
  );
}

/// 付き合った日のほかの記念日 (誕生日・初めて会った日・結婚記念日など)。ふたりで共有する。
/// 保存するのは日付だけ。毎年の分は表示のときに計算する (設計書「カレンダーの作り方」)。
class const SpecialDay({
  required final String id,
  required final SpecialDayKind kind,

  /// birthday は祝う人の名前、other は記念日の名前。
  required final String title,

  /// 誕生日は生まれた日、ほかは記念日になった日 (年も持つ。「◯歳」「◯周年」を数える)。
  required final DateTime date,
  required final String createdBy,

  /// 作った時刻と直した時刻。Firestore ではサーバーの時刻 (Timestamp) で書く。
  required final DateTime createdAt,
  required final DateTime updatedAt,

  /// 毎年くり返すか。誕生日はいつもくり返す。
  final bool yearly = true,
}) {
  SpecialDay copyWith({
    SpecialDayKind? kind,
    String? title,
    DateTime? date,
    bool? yearly,
    DateTime? updatedAt,
  }) => SpecialDay(
    id: id,
    kind: kind ?? this.kind,
    title: title ?? this.title,
    date: date ?? this.date,
    createdBy: createdBy,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    yearly: yearly ?? this.yearly,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.name,
    'title': title,
    'date': ymd(date),
    'createdBy': createdBy,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'yearly': yearly,
  };

  factory fromJson(Map<String, Object?> j) {
    final kind = SpecialDayKind.fromName(j['kind'] as String?);
    return SpecialDay(
      id: j['id']! as String,
      kind: kind,
      title: j['title'] as String? ?? '',
      date: _parseYmd(j['date']! as String),
      createdBy: j['createdBy'] as String? ?? '',
      createdAt: _parseTime(j['createdAt']),
      updatedAt: _parseTime(j['updatedAt']),
      yearly: kind == SpecialDayKind.birthday || (j['yearly'] as bool? ?? true),
    );
  }
}

/// 記念日の種類。名前 (name) を保存データに書く。
enum SpecialDayKind {
  birthday,
  other;

  static SpecialDayKind fromName(String? name) =>
      values.firstWhere((k) => k.name == name, orElse: () => other);
}

/// アプリのデータ全体。
class const AppData({
  /// この端末の利用者。
  required final String uid,
  final Pair? pair,
  final List<Place> places = const [],
  final List<Plan> plans = const [],
  final List<Memory> memories = const [],

  /// 付き合った日のほかの記念日 (誕生日など)。
  final List<SpecialDay> specialDays = const [],

  /// 今日の質問の答え。自分の答えと、自分も答えたあとで見られるようになった相手の答え。
  final List<Answer> answers = const [],

  /// 今日の質問に、だれがいつ答えたか (質問の ID → uid → 答えた日)。答えの中身は持たない。
  /// 相手も読めるので、「相手はもう答えました」を出せる。
  final Map<String, Map<String, DateTime>> questionProgress = const {},
}) {
  /// その ID の行きたい場所。消えていれば (相手が消したときなど) null。
  /// ID の表は、一覧ごとに 1 回だけ作って覚えておく (1 件探すたびに一覧を頭から見ない)。
  Place? placeById(String? id) => id == null
      ? null
      : (_placeIndex[places] ??= _index(places, (p) => p.id))[id];

  /// その ID の思い出。消えていれば null。
  Memory? memoryById(String? id) => id == null
      ? null
      : (_memoryIndex[memories] ??= _index(memories, (m) => m.id))[id];

  /// その ID の予定。消えていれば null。
  Plan? planById(String? id) => id == null
      ? null
      : (_planIndex[plans] ??= _index(plans, (p) => p.id))[id];

  static const version = 1;

  AppData copyWith({
    Pair? pair,
    List<Place>? places,
    List<Plan>? plans,
    List<Memory>? memories,
    List<SpecialDay>? specialDays,
    List<Answer>? answers,
    Map<String, Map<String, DateTime>>? questionProgress,
  }) => AppData(
    uid: uid,
    pair: pair ?? this.pair,
    places: places ?? this.places,
    plans: plans ?? this.plans,
    memories: memories ?? this.memories,
    specialDays: specialDays ?? this.specialDays,
    answers: answers ?? this.answers,
    questionProgress: questionProgress ?? this.questionProgress,
  );

  Map<String, Object?> toJson() => {
    'version': version,
    'uid': uid,
    'pair': pair?.toJson(),
    'places': [for (final p in places) p.toJson()],
    'plans': [for (final p in plans) p.toJson()],
    'memories': [for (final m in memories) m.toJson()],
    'specialDays': [for (final d in specialDays) d.toJson()],
    'answers': [for (final a in answers) a.toJson()],
    'questionProgress': {
      for (final MapEntry(:key, :value) in questionProgress.entries)
        key: questionProgressToJson(value),
    },
  };

  factory fromJson(Map<String, Object?> j) {
    List<T> list<T>(String key, T Function(Map<String, Object?>) f) => [
      for (final e in (j[key] as List<Object?>? ?? const []))
        f(e! as Map<String, Object?>),
    ];
    final pair = j['pair'];
    return AppData(
      uid: j['uid']! as String,
      pair: pair == null ? null : Pair.fromJson(pair as Map<String, Object?>),
      places: list('places', Place.fromJson),
      plans: list('plans', Plan.fromJson),
      memories: list('memories', Memory.fromJson),
      specialDays: list('specialDays', SpecialDay.fromJson),
      answers: list('answers', Answer.fromJson),
      questionProgress: {
        for (final MapEntry(:key, :value)
            in (j['questionProgress'] as Map<String, Object?>? ?? const {})
                .entries)
          key: questionProgressFromJson(value),
      },
    );
  }
}

/// 1 つの質問に、だれがいつ答えたか (uid → 日付) を保存する形 (uid → `yyyy-MM-dd`) にする。
/// Firestore の questions/{id} の answeredOn も同じ形。
Map<String, String> questionProgressToJson(Map<String, DateTime> answeredOn) =>
    {for (final MapEntry(:key, :value) in answeredOn.entries) key: ymd(value)};

/// [questionProgressToJson] の形を読む。日付として読めないものは除く。
Map<String, DateTime> questionProgressFromJson(Object? json) => {
  if (json is Map)
    for (final MapEntry(:key, :value) in json.entries)
      if (key is String) key: ?parseDayKey(value),
};
