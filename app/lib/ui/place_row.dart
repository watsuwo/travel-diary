// 行きたい場所の 1 行の見た目。状態は呼ぶ側が求めて渡す (全体の状態や画面遷移を知らないので、どの一覧でも使える)。
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/planning.dart';
import 'format.dart';
import 'l10n.dart';
import 'list_filter_widgets.dart' show largeText;

/// 予定か行った日の一言 (「5月11日(土)に行く予定」「4月20日(土)に行った」)。どちらもなければ null。
String? placeStatusText(AppLocalizations l, PlaceVisit visit, DateTime today) {
  if (visit.upcoming case final plan?) {
    return l.placeStatusPlanned(formatDate(l, plan.date));
  }
  if (visit.lastVisit case final day?) {
    return l.placeStatusVisited(formatDateNear(l, day, today));
  }
  return null;
}

/// 行きたい場所の 1 行。地の上に区切りの線で並べる (カードにのせず、行の頭に丸いアイコンも置かない)。
/// 名前を太く、その下に地域とタグを補足として小さく、さらに下に [status] と [savedBy] (相手が保存したとき) を
/// 「・」でつながず、それぞれ小さな印を添えて分けて置く。
class PlaceRow extends StatelessWidget {
  const PlaceRow({
    super.key,
    required this.place,
    this.status,
    this.savedBy,
    this.onTap,
  });

  final Place place;

  /// 予定か行った日の一言 ([placeStatusText])。
  final String? status;

  /// 相手が保存した場所なら、相手の呼び名。
  final String? savedBy;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // 文字を大きくしているときは、補足の行を折り返して全部出す (行く予定の日などが切れないように)
    final lines = largeText(context) ? 3 : 1;
    final small = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    // タグと地域は「・」でつながず、それぞれ印を付けて並べる (docs/DESIGN.md の「方針」)。
    // どちらもなければ、その行は出さない (空の行が残ると、名前が上に寄って、行の真ん中に来ない)
    final detail = [
      if (place.tag case final tag?)
        PlaceMeta(
          // 種類ごとのアイコンは行の頭に並んで目立つので使わず、どのタグも同じ札の印にする
          icon: Icons.sell_outlined,
          text: placeTagLabel(l, tag),
          lines: lines,
          style: small,
          iconColor: scheme.onSurfaceVariant,
        ),
      if (place.area case final area?)
        PlaceMeta(
          icon: Icons.place_outlined,
          text: area.label,
          lines: lines,
          style: small,
          iconColor: scheme.onSurfaceVariant,
        ),
    ];
    // 予定か行った日・だれが保存したかは、地域とタグの行から分けて出す (途中で折れて読みにくくならないように)
    final states = [
      if (status case final status?)
        PlaceMeta(
          icon: Icons.event_outlined,
          text: status,
          lines: lines,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
          iconColor: scheme.primary,
        ),
      if (savedBy case final name?)
        PlaceMeta(
          icon: Icons.person_outline,
          text: l.placeSavedBy(name),
          lines: lines,
          style: small,
          iconColor: scheme.onSurfaceVariant,
        ),
    ];
    final rows = [
      if (detail.isNotEmpty) Wrap(spacing: 14, runSpacing: 2, children: detail),
      if (states.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Wrap(spacing: 14, runSpacing: 2, children: states),
        ),
    ];
    return ListTile(
      title: Text(
        place.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      // 補足が 1 行もなければ、名前だけの 1 行にする (行の上下の真ん中にそろう)
      subtitle: rows.isEmpty
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: rows,
            ),
      subtitleTextStyle: small,
      trailing: Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
      onTap: onTap,
    );
  }
}

/// 補足の 1 つ (小さな印と文字)。タグ・地域・予定・保存した人を、「・」でつながず印で分けて並べる。
/// 文字を大きくしているときは、印の右で折り返す。場所の詳細でも使う。
class PlaceMeta extends StatelessWidget {
  const PlaceMeta({
    super.key,
    required this.icon,
    required this.text,
    required this.lines,
    required this.style,
    required this.iconColor,
  });

  final IconData icon;
  final String text;
  final int lines;
  final TextStyle? style;
  final Color iconColor;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 2, right: 4),
        child: ExcludeSemantics(child: Icon(icon, size: 14, color: iconColor)),
      ),
      Flexible(
        child: Text(
          text,
          maxLines: lines,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
    ],
  );
}
