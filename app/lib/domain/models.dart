// アプリのデータ。設計書の 3 つの柱 (行きたい場所・予定・思い出) とペア。
// JSON の項目名は保存データの形なので、変えるときは古い形を読めるようにする (pr-review 2.2)。
import 'busy_days.dart';

/// 日付だけを扱う (時刻は 0 時にそろえる)。予定・記念日・思い出の日付に使う。
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// 日付を `yyyy-MM-dd` の文字列にする。保存データの日付の形 (端末の中・Firestore で同じ)。
String ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime _parseYmd(String s) {
  final [y, m, d] = s.split('-').map(int.parse).toList();
  return DateTime(y, m, d);
}

/// 行きたい場所のタグ (設計書: ご飯・旅行・おでかけ)。名前 (name) を保存データに書く。
/// 表示名は画面の側で、端末の言語に合わせて作る (ui/labels.dart)。
enum PlaceTag {
  food,
  trip,
  outing;

  static PlaceTag fromName(String? name) =>
      values.firstWhere((t) => t.name == name, orElse: () => outing);
}

/// ふたり。members は 1 人 (相手が未参加) か 2 人。
class const Pair({
  required final String id,
  required final List<String> members,

  /// uid → 表示名。
  required final Map<String, String> names,

  /// 付き合った日。記念日はここから表示のときに計算する (データとして持たない)。
  required final DateTime startedOn,

  /// 相手に送る招待コード。
  required final String inviteCode,

  /// ペアを解除した時刻。解除していなければ null。ここから 30 日後にデータを消す (retention.dart)。
  final DateTime? unpairedAt,

  /// 解除した人の uid。解除は一方だけでできる (相手の承認は要らない)。
  final String? unpairedBy,
}) {
  bool get isComplete => members.length >= 2;

  bool get isUnpaired => unpairedAt != null;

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
  }) => Pair(
    id: id,
    members: members ?? this.members,
    names: names ?? this.names,
    startedOn: startedOn ?? this.startedOn,
    inviteCode: inviteCode,
    unpairedAt: unpairedAt,
    unpairedBy: unpairedBy,
  );

  /// by が at に解除したペア。
  Pair unpair({required String by, required DateTime at}) => Pair(
    id: id,
    members: members,
    names: names,
    startedOn: startedOn,
    inviteCode: inviteCode,
    unpairedAt: at,
    unpairedBy: by,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'members': members,
    'names': names,
    'startedOn': ymd(startedOn),
    'inviteCode': inviteCode,
    // 解除していなければ書かない (Firestore では、項目がないペアは定期削除の検索に出てこない)
    if (unpairedAt case final at?) 'unpairedAt': at.toIso8601String(),
    'unpairedBy': ?unpairedBy,
  };

  factory fromJson(Map<String, Object?> j) => Pair(
    id: j['id']! as String,
    members: (j['members']! as List<Object?>).cast<String>(),
    names: (j['names'] as Map<String, Object?>? ?? const {}).map(
      (k, v) => MapEntry(k, v! as String),
    ),
    startedOn: _parseYmd(j['startedOn']! as String),
    inviteCode: j['inviteCode'] as String? ?? '',
    // 解除の項目は後から足した。古いデータにはないので null (解除していない) として読む。
    // 端末の中の JSON は ISO 8601 の文字列、Firestore からは DateTime (Timestamp を置き換えたもの) で届く
    unpairedAt: switch (j['unpairedAt']) {
      final String s => DateTime.parse(s),
      final DateTime d => d,
      _ => null,
    },
    unpairedBy: j['unpairedBy'] as String?,
  );
}

/// 行きたい場所。
class const Place({
  required final String id,
  required final String name,
  required final PlaceTag tag,
  required final String addedBy,
  required final DateTime createdAt,

  /// 共有元の URL (Instagram・Google マップなど)。
  final String url = '',
  final String address = '',
  final String memo = '',

  /// ハートした人の uid。
  final Set<String> hearts = const {},

  /// 地図に置く位置。共有元の URL から読み取るか、地図で決める。わからなければ null (地図には出ない)。
  final PlaceLocation? location,
}) {
  /// ふたりともハートした (マッチ)。
  bool isMatchedIn(Pair pair) =>
      pair.isComplete && pair.members.every(hearts.contains);

  Place copyWith({
    String? name,
    PlaceTag? tag,
    String? url,
    String? address,
    String? memo,
    Set<String>? hearts,
    PlaceLocation? location,
    bool clearLocation = false,
  }) => Place(
    id: id,
    name: name ?? this.name,
    tag: tag ?? this.tag,
    addedBy: addedBy,
    createdAt: createdAt,
    url: url ?? this.url,
    address: address ?? this.address,
    memo: memo ?? this.memo,
    hearts: hearts ?? this.hearts,
    location: clearLocation ? null : location ?? this.location,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'tag': tag.name,
    'addedBy': addedBy,
    'createdAt': createdAt.toIso8601String(),
    'url': url,
    'address': address,
    'memo': memo,
    'hearts': hearts.toList()..sort(),
    // 位置がないときも null を書く (書き換えで位置を消せるように)。古い版は読まずに無視する
    'lat': location?.lat,
    'lng': location?.lng,
  };

  factory fromJson(Map<String, Object?> j) => Place(
    id: j['id']! as String,
    name: j['name']! as String,
    tag: PlaceTag.fromName(j['tag'] as String?),
    addedBy: j['addedBy'] as String? ?? '',
    createdAt: DateTime.parse(j['createdAt']! as String),
    url: j['url'] as String? ?? '',
    address: j['address'] as String? ?? '',
    memo: j['memo'] as String? ?? '',
    hearts: {...(j['hearts'] as List<Object?>? ?? const []).cast<String>()},
    location: PlaceLocation.tryParse(j['lat'], j['lng']),
  );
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

/// ふたりの予定。
class const Plan({
  required final String id,
  required final String title,
  required final DateTime date,
  required final String createdBy,

  /// 行きたい場所から予定にしたときの元の場所。
  final String? placeId,
  final String address = '',
  final String memo = '',
}) {
  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'date': ymd(date),
    'createdBy': createdBy,
    'placeId': placeId,
    'address': address,
    'memo': memo,
  };

  factory fromJson(Map<String, Object?> j) => Plan(
    id: j['id']! as String,
    title: j['title']! as String,
    date: _parseYmd(j['date']! as String),
    createdBy: j['createdBy'] as String? ?? '',
    placeId: j['placeId'] as String?,
    address: j['address'] as String? ?? '',
    memo: j['memo'] as String? ?? '',
  );
}

/// 「この日どう？」。行きたい場所に行く日の候補 (3 日まで) を相手に聞く (docs/DESIGN.md の「06 日付を選ぶ: 行く日の相談」)。
/// 相手が 1 日を選ぶと予定になり、これは消える。決まる前の相談なので、ペア解除のあとの書き出しには入れない。
class const Proposal({
  required final String id,

  /// 行く場所の名前 (予定の題になる)。
  required final String title,

  /// 行きたい場所から聞いたときの元の場所。同じ場所の「この日どう？」は 1 つまで。
  final String? placeId,

  /// 候補の日 (日付だけ、早い順)。
  required final List<DateTime> dates,
  required final String createdBy,
  required final DateTime createdAt,

  /// 相手が「どの日も都合が悪い」を押した時刻。まだなら null。
  final DateTime? declinedAt,
}) {
  /// 候補の日の上限。
  static const maxDates = 3;

  bool get isDeclined => declinedAt != null;

  Proposal decline(DateTime at) => Proposal(
    id: id,
    title: title,
    placeId: placeId,
    dates: dates,
    createdBy: createdBy,
    createdAt: createdAt,
    declinedAt: at,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'placeId': placeId,
    'dates': [for (final d in dates) ymd(d)],
    'createdBy': createdBy,
    'createdAt': createdAt.toIso8601String(),
    if (declinedAt case final at?) 'declinedAt': at.toIso8601String(),
  };

  factory fromJson(Map<String, Object?> j) => Proposal(
    id: j['id']! as String,
    title: j['title'] as String? ?? '',
    placeId: j['placeId'] as String?,
    dates: [
      for (final d in j['dates'] as List<Object?>? ?? const []) ?parseDayKey(d),
    ]..sort(),
    createdBy: j['createdBy'] as String? ?? '',
    createdAt: DateTime.parse(j['createdAt']! as String),
    declinedAt: switch (j['declinedAt']) {
      final String s => DateTime.parse(s),
      _ => null,
    },
  );
}

/// 思い出。予定から作るか、単独で作る。
class const Memory({
  required final String id,
  required final String title,
  required final DateTime date,
  required final String createdBy,
  final String? planId,
  final String? placeId,

  /// ひとこと日記。
  final String note = '',

  /// 写真。アプリのフォルダからの相対パス (iOS は更新でコンテナのパスが変わるので、絶対パスを持たない)。
  final List<String> photos = const [],
}) {
  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'date': ymd(date),
    'createdBy': createdBy,
    'planId': planId,
    'placeId': placeId,
    'note': note,
    'photos': photos,
  };

  factory fromJson(Map<String, Object?> j) => Memory(
    id: j['id']! as String,
    title: j['title']! as String,
    date: _parseYmd(j['date']! as String),
    createdBy: j['createdBy'] as String? ?? '',
    planId: j['planId'] as String?,
    placeId: j['placeId'] as String?,
    note: j['note'] as String? ?? '',
    photos: (j['photos'] as List<Object?>? ?? const []).cast<String>(),
  );
}

/// 答え合わせの質問への答え (domain/questions.dart)。書き直しはしない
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

  /// 毎年くり返すか。誕生日はいつもくり返す。
  final bool yearly = true,
}) {
  SpecialDay copyWith({
    SpecialDayKind? kind,
    String? title,
    DateTime? date,
    bool? yearly,
  }) => SpecialDay(
    id: id,
    kind: kind ?? this.kind,
    title: title ?? this.title,
    date: date ?? this.date,
    createdBy: createdBy,
    yearly: yearly ?? this.yearly,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.name,
    'title': title,
    'date': ymd(date),
    'createdBy': createdBy,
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

  /// ふたりそれぞれの「予定あり」の日 (uid → 日付)。端末カレンダーの読み取りをオンにした人の分だけある。
  /// 日付だけで、予定の中身は持たない (docs/PRODUCT.md「カレンダーの作り方」)。
  final Map<String, Set<DateTime>> busy = const {},

  /// 答え合わせの質問の答え。自分の答えと、自分も答えたあとで見られるようになった相手の答え。
  final List<Answer> answers = const [],

  /// 答え合わせの質問に、だれがいつ答えたか (質問の ID → uid → 答えた日)。答えの中身は持たない。
  /// 相手も読めるので、「相手はもう答えました」を出せる。
  final Map<String, Map<String, DateTime>> questionProgress = const {},

  /// 「この日どう？」(相手の返事を待っているもの・断られたもの)。
  final List<Proposal> proposals = const [],
}) {
  /// ふたりのどちらかに「予定あり」の日。
  Set<DateTime> get busyDays => {for (final days in busy.values) ...days};

  /// その ID の行きたい場所。消えていれば (相手が消したときなど) null。
  Place? placeById(String? id) => places.where((p) => p.id == id).firstOrNull;

  /// その ID の思い出。消えていれば null。
  Memory? memoryById(String? id) =>
      memories.where((m) => m.id == id).firstOrNull;

  static const version = 1;

  AppData copyWith({
    Pair? pair,
    List<Place>? places,
    List<Plan>? plans,
    List<Memory>? memories,
    List<SpecialDay>? specialDays,
    Map<String, Set<DateTime>>? busy,
    List<Answer>? answers,
    Map<String, Map<String, DateTime>>? questionProgress,
    List<Proposal>? proposals,
  }) => AppData(
    uid: uid,
    pair: pair ?? this.pair,
    places: places ?? this.places,
    plans: plans ?? this.plans,
    memories: memories ?? this.memories,
    specialDays: specialDays ?? this.specialDays,
    busy: busy ?? this.busy,
    answers: answers ?? this.answers,
    questionProgress: questionProgress ?? this.questionProgress,
    proposals: proposals ?? this.proposals,
  );

  Map<String, Object?> toJson() => {
    'version': version,
    'uid': uid,
    'pair': pair?.toJson(),
    'places': [for (final p in places) p.toJson()],
    'plans': [for (final p in plans) p.toJson()],
    'memories': [for (final m in memories) m.toJson()],
    'specialDays': [for (final d in specialDays) d.toJson()],
    'busy': {
      for (final MapEntry(:key, :value) in busy.entries)
        key: [for (final d in value) ymd(d)]..sort(),
    },
    'answers': [for (final a in answers) a.toJson()],
    'questionProgress': {
      for (final MapEntry(:key, :value) in questionProgress.entries)
        key: questionProgressToJson(value),
    },
    'proposals': [for (final p in proposals) p.toJson()],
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
      // 記念日は後から足した。古いデータにはないので空として読む
      specialDays: list('specialDays', SpecialDay.fromJson),
      busy: {
        for (final MapEntry(:key, :value)
            in (j['busy'] as Map<String, Object?>? ?? const {}).entries)
          key: busyDaysFromJson(value),
      },
      // 答え合わせの質問は後から足した。古いデータにはないので空として読む
      answers: list('answers', Answer.fromJson),
      questionProgress: {
        for (final MapEntry(:key, :value)
            in (j['questionProgress'] as Map<String, Object?>? ?? const {})
                .entries)
          key: questionProgressFromJson(value),
      },
      // 「この日どう？」は後から足した。古いデータにはないので空として読む
      proposals: list('proposals', Proposal.fromJson),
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
