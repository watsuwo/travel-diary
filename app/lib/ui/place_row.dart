// 行きたい場所の 1 行の見た目。状態は呼ぶ側が求めて渡す (全体の状態や画面遷移を知らないので、どの一覧でも使える)。
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/planning.dart';
import 'format.dart';
import 'icon_tile.dart';
import 'l10n.dart';
import 'list_filter_widgets.dart' show largeText;

/// 予定か行った日の一言 (「5月11日(土)に行く予定」「4月20日(土)に行った」)。どちらもなければ null。
String? placeStatusText(AppLocalizations l, PlaceVisit visit, DateTime today) {
  if (visit.upcoming case final plan?) {
    return l.placeStatusPlanned(formatPlanDates(l, plan));
  }
  if (visit.lastVisit case final day?) {
    return l.placeStatusVisited(formatDateNear(l, day, today));
  }
  return null;
}

/// 名前の下に地域、保存者、予定の有無を並べる。
class PlaceRow extends StatelessWidget {
  const PlaceRow({
    super.key,
    required this.place,
    this.visit = PlaceVisit.none,
    required this.today,
    this.savedBy,
    this.onTap,
    this.onLongPress,
  });

  final Place place;

  /// 予定と行った日。
  final PlaceVisit visit;
  final DateTime today;

  /// 相手が保存した場所なら、相手の呼び名。
  final String? savedBy;

  final VoidCallback? onTap;

  /// 長押しで消す (確かめてから)。
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // 文字を大きくしているときは、補足を折り返して全部出す
    final lines = largeText(context) ? 3 : 1;
    final small = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final status = placeStatusText(l, visit, today);
    final semantics = [
      place.name,
      if (place.tag case final tag?) placeTagLabel(l, tag),
      if (place.area case final area?) area.label,
      status ?? l.placeStubUndecided,
      ?placeEventPeriodText(l, place, today),
      if (savedBy case final name?) l.placeSavedBy(name),
    ].join(l.listSeparator);
    final period = placeEventPeriodText(l, place, today);
    final meta = small?.copyWith(fontSize: 13);
    return Semantics(
      label: semantics,
      button: onTap != null,
      onTap: onTap,
      // 長押しは読み上げでは届きにくいので、操作の一覧にも「削除」を出す
      customSemanticsActions: {
        CustomSemanticsAction(label: context.l10n.commonDeleteTooltip):
            ?onLongPress,
      },
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // タグのアイコン。一覧を流し見たとき、種類が形で分かる
              Padding(
                padding: const EdgeInsets.only(top: 2, right: 12),
                child: PlaceTagTile(tag: place.tag),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place.name,
                      maxLines: lines + 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                      ),
                    ),
                    if (place.tag != null ||
                        place.area != null ||
                        savedBy != null) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (place.tag case final tag?)
                            PlaceTagBadge(
                              key: Key('place.${place.id}.tag'),
                              label: placeTagLabel(l, tag),
                            ),
                          if (place.area case final area?)
                            PlaceMeta(
                              icon: Icons.place_outlined,
                              text: area.label,
                              lines: lines,
                              style: meta,
                              iconColor: scheme.onSurfaceVariant,
                            ),
                          if (savedBy case final name?)
                            PlaceMeta(
                              icon: Icons.person_outline,
                              text: l.placeSavedBy(name),
                              lines: lines,
                              style: meta,
                              iconColor: scheme.onSurfaceVariant,
                            ),
                        ],
                      ),
                    ],
                    if (period != null) ...[
                      const SizedBox(height: 6),
                      PlaceMeta(
                        key: Key('place.${place.id}.period'),
                        icon: Icons.local_activity_outlined,
                        text: period,
                        lines: lines,
                        style: small?.copyWith(
                          fontSize: 13,
                          // 会期は予定と同じ青緑 (ローズは記念日の色なので使わない。2026-12-10)
                          color: place.endedBy(today)
                              ? scheme.outline
                              : scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                        iconColor: place.endedBy(today)
                            ? scheme.outline
                            : scheme.primary,
                      ),
                    ],
                    if (status != null) ...[
                      const SizedBox(height: 6),
                      PlaceMeta(
                        icon: visit.upcoming != null
                            ? Icons.calendar_today_outlined
                            : Icons.check,
                        text: status,
                        lines: lines,
                        style: small?.copyWith(
                          fontSize: 13,
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                        iconColor: scheme.onSurface,
                      ),
                    ],
                  ],
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// イベントから入れた場所の会期 (まだ始まっていなければ「1月8日(金)〜1月30日(土)」、始まっていれば「12月21日(日)まで」、
/// 過ぎたら「会期終了」)。会期のない場所は null。
String? placeEventPeriodText(AppLocalizations l, Place place, DateTime today) =>
    switch ((place.startsOn, place.endsOn)) {
      (_, null) => null,
      _ when place.endedBy(today) => l.placeEventEnded,
      (final start?, final end?) when start.isAfter(dateOnly(today)) =>
        start == end
            ? l.eventsOnly(formatDate(l, start))
            : l.eventsPeriodRange(formatDate(l, start), formatDate(l, end)),
      (_, final end?) => l.eventsUntil(formatDate(l, end)),
    };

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
  Widget build(BuildContext context) {
    // 印は 1 行目の真ん中にそろえる。上の余白を決め打ちにすると、行の高さが違う文字 (本文は 1.6) でずれる
    final scaler = MediaQuery.textScalerOf(context);
    final fontSize = style?.fontSize ?? 12;
    final line = scaler.scale(fontSize) * (style?.height ?? 1.4);
    final iconSize = scaler.scale(fontSize + 2);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(
            top: ((line - iconSize) / 2).clamp(0, double.infinity),
            right: 4,
          ),
          child: ExcludeSemantics(
            child: Icon(icon, size: iconSize, color: iconColor),
          ),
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
}

/// 行きたい場所のタグのアイコン (タグがなければピン)。ほかの一覧の頭のアイコンと同じ形。
class PlaceTagTile extends StatelessWidget {
  const PlaceTagTile({super.key, required this.tag});

  final PlaceTag? tag;

  @override
  Widget build(BuildContext context) => IconTile(icon: placeTagIcon(tag));
}

/// タグの名前の小さな札。押せない (絞り込みは「絞り込み」から)。
class PlaceTagBadge extends StatelessWidget {
  const PlaceTagBadge({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
