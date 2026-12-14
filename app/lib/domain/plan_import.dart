// 予定の取り込み (docs/DESIGN.md「07 予定の取り込み」)。端末のカレンダーや .ics のファイル (ライフベア・Google カレンダーなどから
// 書き出したもの) の予定を、本人が選んだものだけ、ふたりの予定として足す。
// 読んだ予定は選ぶ画面に出すだけで、選ばなかったものはどこにも保存しない・送らない。
import 'models.dart';

/// 予定の名前の長さの上限 (firestore.rules の plans の title と同じ)。
const maxPlanTitleLength = 200;

/// 予定の住所の長さの上限 (firestore.rules の plans の address と同じ)。
const maxPlanAddressLength = 300;

/// ほかのカレンダーの予定 1 つ (予定にするのに要るところだけ)。
class const ExternalEvent({
  /// 読んだ元の中で予定を見分ける値 (端末のカレンダーの id・.ics の UID と開始)。選ぶ画面だけで使い、保存しない。
  required final String id,
  required final String title,

  /// 初日 (0 時)。
  required final DateTime date,

  /// 最後の日 (0 時。1 日の予定は [date] と同じ)。
  required final DateTime lastDay,

  /// 開始時刻 ("HH:mm")。終日の予定は null。
  final String? startTime,

  /// 場所 (カレンダーの「場所」の欄。住所のことも、店の名前のこともある)。
  final String location = '',

  /// 端末のカレンダーの id (予定の同期で、どのカレンダーの予定かを見分ける)。.ics の予定は空。
  final String calendarId = '',
}) {
  /// 何日の予定か (1 日の予定は 1)。
  int get dayCount => planDayCount(date, lastDay);

  /// カレンダーの開始・終わりから作る。終わりは含まない (終日の予定は最後の日の翌日の 0 時、
  /// 0 時ちょうどに終わる予定はその日を含まない)。終日の予定の日付は、年月日をそのまま端末の日付として渡す。
  factory fromRange({
    required String id,
    required String title,
    required DateTime start,
    required DateTime end,
    required bool allDay,
    String location = '',
    String calendarId = '',
  }) {
    final first = dateOnly(start);
    // 終わりの 1 秒前の日が最後の日。終わりが開始より前・同じなら 1 日の予定
    final last = end.isAfter(start)
        ? dateOnly(end.subtract(const Duration(seconds: 1)))
        : first;
    return ExternalEvent(
      id: id,
      title: _clip(_oneLine(title), maxPlanTitleLength),
      date: first,
      lastDay: last.isBefore(first) ? first : last,
      startTime: allDay ? null : _hhmm(start),
      location: _clip(_oneLine(location), maxPlanAddressLength),
      calendarId: calendarId,
    );
  }
}

/// 取り込めない理由。
enum ImportBlock {
  /// 同じ名前・同じ初日の予定がもうある (前に取り込んだものも含む)。
  added,

  /// 予定にできる日数 ([maxPlanDays]) より長い。
  tooLong,
}

/// 選ぶ画面に出す 1 行。[block] があれば選べない。
typedef ImportCandidate = ({ExternalEvent event, ImportBlock? block});

/// 選ぶ画面に出す予定。名前のない予定は出さない。同じ名前・同じ初日の予定は 1 つにまとめる
/// (同じ予定が 2 つのカレンダーに入っていることがある)。日付・開始時刻の順 (時刻のない予定はその日の最後)。
/// [from] があれば、それより前に終わった予定は出さない。
List<ImportCandidate> importCandidates(
  Iterable<ExternalEvent> events, {
  required List<Plan> existing,
  DateTime? from,
}) {
  String key(String title, DateTime date) => '${ymd(date)}\n${title.trim()}';
  final have = {for (final p in existing) key(p.title, p.date)};
  final seen = <String>{};
  final out = <ImportCandidate>[];
  final start = from == null ? null : dateOnly(from);
  for (final e in events) {
    if (e.title.trim().isEmpty) continue;
    if (start != null && e.lastDay.isBefore(start)) continue;
    final k = key(e.title, e.date);
    if (!seen.add(k)) continue;
    out.add((
      event: e,
      block: have.contains(k)
          ? ImportBlock.added
          : e.dayCount > maxPlanDays
          ? ImportBlock.tooLong
          : null,
    ));
  }
  out.sort((a, b) {
    final d = a.event.date.compareTo(b.event.date);
    if (d != 0) return d;
    final ta = a.event.startTime, tb = b.event.startTime;
    if (ta == tb) return 0;
    if (ta == null) return 1;
    if (tb == null) return -1;
    return ta.compareTo(tb);
  });
  return out;
}

/// .ics (iCalendar, RFC 5545) の文から予定 (VEVENT) を読む。
/// - 取り消した予定 (STATUS:CANCELLED) は読まない
/// - くり返しの予定 (RRULE) は最初の 1 回だけ (おでかけの予定はくり返さないので、展開しない)
/// - TZID の付いた時刻は、端末の時刻として読む (タイムゾーンの表を持たない。日本の予定はたいてい端末と同じ)
/// 読めない予定は飛ばす。VCALENDAR でなければ [FormatException]。
List<ExternalEvent> parseIcs(String text) {
  final lines = _unfold(text);
  if (!lines.any((l) => l.toUpperCase() == 'BEGIN:VCALENDAR')) {
    throw const FormatException('iCalendar ではない');
  }
  final out = <ExternalEvent>[];
  Map<String, _IcsProp>? event;
  var depth = 0; // VEVENT の中の VALARM などを飛ばす
  for (final line in lines) {
    final upper = line.toUpperCase();
    if (upper == 'BEGIN:VEVENT') {
      event = {};
      depth = 0;
      continue;
    }
    if (event == null) continue;
    if (upper.startsWith('BEGIN:')) {
      depth++;
      continue;
    }
    if (upper.startsWith('END:') && depth > 0) {
      depth--;
      continue;
    }
    if (upper == 'END:VEVENT') {
      final e = _eventFrom(event, out.length);
      if (e != null) out.add(e);
      event = null;
      continue;
    }
    if (depth > 0) continue;
    final p = _IcsProp.parse(line);
    if (p != null) event.putIfAbsent(p.name, () => p);
  }
  return out;
}

class _IcsProp {
  _IcsProp(this.name, this.params, this.value);

  final String name;
  final Map<String, String> params;
  final String value;

  /// `NAME;PARAM=V;PARAM2="V":value` を分ける。引用符の中の : と ; は区切りにしない。
  static _IcsProp? parse(String line) {
    var quoted = false;
    var colon = -1;
    for (var i = 0; i < line.length; i++) {
      final c = line[i];
      if (c == '"') quoted = !quoted;
      if (c == ':' && !quoted) {
        colon = i;
        break;
      }
    }
    if (colon <= 0) return null;
    final head = line.substring(0, colon).split(';');
    final params = <String, String>{};
    for (final p in head.skip(1)) {
      final eq = p.indexOf('=');
      if (eq > 0) {
        params[p.substring(0, eq).toUpperCase()] = p
            .substring(eq + 1)
            .replaceAll('"', '');
      }
    }
    return _IcsProp(
      head.first.toUpperCase(),
      params,
      line.substring(colon + 1),
    );
  }
}

ExternalEvent? _eventFrom(Map<String, _IcsProp> e, int index) {
  if (e['STATUS']?.value.trim().toUpperCase() == 'CANCELLED') return null;
  final startProp = e['DTSTART'];
  if (startProp == null) return null;
  final start = _icsTime(startProp);
  if (start == null) return null;
  final allDay =
      startProp.params['VALUE']?.toUpperCase() == 'DATE' ||
      !startProp.value.contains('T');
  final endProp = e['DTEND'];
  final end =
      (endProp == null ? null : _icsTime(endProp)) ??
      _plusDuration(start, e['DURATION']?.value) ??
      // 終わりがなければ、終日の予定は 1 日、時刻の予定は開始の時刻だけ
      (allDay ? DateTime(start.year, start.month, start.day + 1) : start);
  final uid = e['UID']?.value ?? 'event$index';
  return ExternalEvent.fromRange(
    id: '$uid@${startProp.value}',
    title: _unescape(e['SUMMARY']?.value ?? ''),
    start: start,
    end: end,
    allDay: allDay,
    location: _unescape(e['LOCATION']?.value ?? ''),
  );
}

/// `20240504` (日付)・`20240504T120000` (端末の時刻)・`20240504T030000Z` (UTC) を読む。
DateTime? _icsTime(_IcsProp p) {
  final m = RegExp(r'^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})?(Z)?)?$')
      .firstMatch(p.value.trim());
  if (m == null) return null;
  int at(int i) => int.parse(m.group(i) ?? '0');
  if (m.group(4) == null) return DateTime(at(1), at(2), at(3));
  if (m.group(7) != null) {
    return DateTime.utc(at(1), at(2), at(3), at(4), at(5), at(6)).toLocal();
  }
  return DateTime(at(1), at(2), at(3), at(4), at(5), at(6));
}

/// `P1D`・`PT1H30M`・`P1W` などの長さを足す。読めなければ null。
DateTime? _plusDuration(DateTime start, String? value) {
  if (value == null) return null;
  final m = RegExp(
    r'^P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$',
  ).firstMatch(value.trim());
  if (m == null) return null;
  int at(int i) => int.parse(m.group(i) ?? '0');
  // 日はカレンダーの日で足す (夏時間でもずれないよう)
  return DateTime(
    start.year,
    start.month,
    start.day + at(1) * 7 + at(2),
    start.hour + at(3),
    start.minute + at(4),
    start.second + at(5),
  );
}

/// 折り返した行 (CRLF のあとに空白・タブ) をつなぐ。
List<String> _unfold(String text) {
  final out = <String>[];
  for (final raw
      in text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n')) {
    if ((raw.startsWith(' ') || raw.startsWith('\t')) && out.isNotEmpty) {
      out[out.length - 1] += raw.substring(1);
    } else if (raw.isNotEmpty) {
      out.add(raw);
    }
  }
  return out;
}

/// TEXT の値の `\n`・`\,`・`\;`・`\\` を戻す。
String _unescape(String s) => s.replaceAllMapped(
  RegExp(r'\\([nN,;\\])'),
  (m) => switch (m.group(1)!) {
    'n' || 'N' => '\n',
    final c => c,
  },
);

/// 改行と続く空白を 1 つの空白にする (予定の名前と住所は 1 行)。
String _oneLine(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

String _clip(String s, int max) =>
    s.runes.length <= max ? s : String.fromCharCodes(s.runes.take(max));

String _hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
