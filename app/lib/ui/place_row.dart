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

/// 行きたい場所の 1 行。左にタグのアイコン、名前、その下に地域・タグ、[status]、[savedBy] (相手が保存したとき)。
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
    // 文字を大きくしているときは、補足の行を折り返して全部出す (行く予定の日などが切れないように)
    final lines = largeText(context) ? 3 : 1;
    // 地域・タグがなければ、その行は出さない (空の行が残ると、名前が上に寄って、アイコンの高さの真ん中に来ない)
    final detail = [
      if (place.area case final area?) area.label,
      if (place.tag != null) placeTagLabel(l, place.tag!),
    ].join(l.listSeparator);
    // 予定か行った日・だれが保存したかは、地域とタグの行から分けて出す (途中で折れて読みにくくならないように)
    final rows = [
      if (detail.isNotEmpty)
        Text(detail, maxLines: lines, overflow: TextOverflow.ellipsis),
      if (status case final status?)
        Text(
          status,
          maxLines: lines,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
      if (savedBy case final name?)
        Text(
          l.placeSavedBy(name),
          maxLines: lines,
          overflow: TextOverflow.ellipsis,
        ),
    ];
    return ListTile(
      title: Text(place.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      // 補足が 1 行もなければ、名前だけの 1 行にする (アイコンと上下の真ん中にそろう)
      subtitle: rows.isEmpty
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: rows,
            ),
      leading: CircleAvatar(
        backgroundColor: theme.colorScheme.surfaceContainerHighest,
        child: Icon(
          placeTagIcon(place.tag),
          // 色を必ず指定する (指定しないと onPrimaryContainer になり、ライトでは白で見えない)
          color: theme.colorScheme.primary,
        ),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
