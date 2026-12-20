// 保存データの日付 ("2024-05-04"、[ymd] の形) を読む。
import 'models.dart';

/// "2024-05-04" ([ymd] の形) を日付にする。形が違えば null (保存データを読むとき)。
DateTime? parseDayKey(Object? v) {
  if (v is! String) return null;
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(v);
  if (m == null) return null;
  final d = DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  return ymd(d) == v ? d : null;
}

/// 保存した日付の並び (["2024-05-04", …]) を読む。形の違うものは飛ばす。
Set<DateTime> dayKeysFromJson(Object? v) => {
  for (final e in v is List ? v : const []) ?parseDayKey(e),
};
