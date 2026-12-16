// ホームの「相手の新着」に並べるもの (docs/DESIGN.md の「02 ホーム: 相手の新着」)。
import 'anniversary.dart';
import 'models.dart';

/// 新着の種類。
enum NewsKind { place, memory }

class const NewsItem({
  required final NewsKind kind,
  required final String id,
  required final String title,

  /// 保存した時刻 (場所) か、思い出の日付。
  required final DateTime at,

  /// 場所のタグ (場所のとき)。行の左のアイコンに使う。
  final PlaceTag? tag,

  /// 思い出のいちばん目の写真 (あれば)。行の左に出す。
  final String? photo,
});

/// 新着として出す日数 (今日を含む)。
const partnerNewsDays = 7;

/// 出す数。
const partnerNewsLimit = 3;

/// 相手が 7 日以内に保存した行きたい場所と、7 日以内の日付で相手が残した思い出。新しい順に 3 つまで。
/// 相手がまだいない・ペアを解除したあとは空。
List<NewsItem> partnerNews(AppData data, DateTime now) {
  final pair = data.pair;
  final partner = pair?.partnerOf(data.uid);
  if (pair == null || partner == null || pair.isUnpaired) return const [];
  bool recent(DateTime at) {
    final days = daysUntil(at, now);
    return days <= 0 && days > -partnerNewsDays;
  }

  final items = [
    for (final p in data.places)
      if (p.addedBy == partner && recent(p.createdAt))
        NewsItem(
          kind: NewsKind.place,
          id: p.id,
          title: p.name,
          at: p.createdAt,
          tag: p.tag,
        ),
    for (final m in data.memories)
      // 思い出の日ではなく、残した日で新着にする (去年の旅行を今日残しても出るように。2026-12-16)
      if (m.createdBy == partner && recent(m.createdAt))
        NewsItem(
          kind: NewsKind.memory,
          id: m.id,
          title: m.title,
          at: m.createdAt,
          photo: m.photos.firstOrNull,
        ),
  ]..sort((a, b) => b.at.compareTo(a.at));
  return items.take(partnerNewsLimit).toList();
}
