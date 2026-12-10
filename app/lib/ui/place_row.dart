// 行きたい場所の 1 行の見た目。状態は呼ぶ側が求めて渡す (全体の状態や画面遷移を知らないので、どの一覧でも使える)。
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/planning.dart';
import 'format.dart';
import 'l10n.dart';
import 'list_filter_widgets.dart' show largeText;
import 'theme.dart';
import 'ticket.dart';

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

/// 行きたい場所の 1 枚。行き先の切符の形にする (2026-12-10。前は地の上に区切りの線で名前と補足を並べただけで、
/// 寂しく見えた)。左に札 (タグ)・太い名前・地域・だれが保存したか、右の半券に行く日 (予定があれば)・行った日・
/// 「日付未定」を置く。札・半券のどちらも、色の付いた丸のアイコンは使わない。
class PlaceRow extends StatelessWidget {
  const PlaceRow({
    super.key,
    required this.place,
    this.visit = PlaceVisit.none,
    required this.today,
    this.savedBy,
    this.onTap,
  });

  final Place place;

  /// 予定と行った日。
  final PlaceVisit visit;
  final DateTime today;

  /// 相手が保存した場所なら、相手の呼び名。
  final String? savedBy;

  final VoidCallback? onTap;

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
    return TicketFace(
      semanticLabel: semantics,
      onTap: onTap,
      stubWidth: 84,
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      stub: _PlaceStub(visit: visit, today: today),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (place.tag case final tag?) ...[
            TicketLabel(placeTagLabel(l, tag)),
            const SizedBox(height: 8),
          ],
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
          if (place.area case final area?) ...[
            const SizedBox(height: 2),
            Text(
              area.label,
              maxLines: lines,
              overflow: TextOverflow.ellipsis,
              style: small,
            ),
          ],
          if (period != null) ...[
            const SizedBox(height: 2),
            Text(
              period,
              key: Key('place.${place.id}.period'),
              maxLines: lines,
              overflow: TextOverflow.ellipsis,
              style: small?.copyWith(
                color: place.endedBy(today) ? scheme.outline : scheme.tertiary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (savedBy case final name?) ...[
            const SizedBox(height: 2),
            Text(
              l.placeSavedBy(name),
              maxLines: lines,
              overflow: TextOverflow.ellipsis,
              style: small,
            ),
          ],
        ],
      ),
    );
  }
}

/// イベントから入れた場所の会期 (「12月21日(日)まで」、過ぎたら「会期終了」)。会期のない場所は null。
String? placeEventPeriodText(AppLocalizations l, Place place, DateTime today) =>
    switch (place.endsOn) {
      null => null,
      _ when place.endedBy(today) => l.placeEventEnded,
      final end => l.eventsUntil(formatDate(l, end)),
    };

/// 行きたい場所の切符の半券。行く日 (予定) か行った日を数字の書体で大きく、どちらもなければ「日付未定」。
class _PlaceStub extends StatelessWidget {
  const _PlaceStub({required this.visit, required this.today});

  final PlaceVisit visit;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final small = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.6,
      color: scheme.onSurfaceVariant,
    );
    final (label, day, color) = switch (visit) {
      PlaceVisit(upcoming: final plan?) => (
        l.placeStubPlanned,
        plan.date,
        scheme.onSurface,
      ),
      PlaceVisit(lastVisit: final last?) => (
        l.placeStubVisited,
        last,
        scheme.onSurfaceVariant,
      ),
      _ => (null, null, scheme.outline),
    };
    // 半券は飾りを兼ねるので、文字を大きくしても幅に収まるよう縮める (読み上げは切符全体で読む)
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label ?? l.placeStubUndecided, style: small),
          const SizedBox(height: 4),
          Text(
            day == null
                ? '--.--'
                : day.year == today.year
                ? '${day.month}.${day.day}'
                : '${day.year % 100}.${day.month}.${day.day}',
            style: AppTheme.numerals(
              day != null && day.year != today.year ? 20 : 26,
              color: color,
              weight: FontWeight.w600,
              height: 1,
            ),
          ),
          if (day != null) ...[
            const SizedBox(height: 2),
            Text(
              DateFormat.E(l.localeName).format(day),
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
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
