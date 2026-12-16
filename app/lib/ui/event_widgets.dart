import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/events.dart';
import '../state/app_controller.dart';
import 'format.dart';
import 'icon_tile.dart';
import 'l10n.dart';
import 'place_row.dart' show PlaceMeta;

/// イベントの 1 行 (docs/DESIGN.md「イベント」)。名前・会期と市区町村・新着、右に「行きたい」。
/// 行を押すと、分かっていることのシートを開く。ホームの節と 12 イベントの一覧で使う。
class EventRow extends ConsumerWidget {
  const EventRow({super.key, required this.event, required this.feed});

  final EventItem event;
  final EventFeed feed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final today = ref.watch(clockProvider)();
    final e = event;
    final where = e.area ?? (e.venueName.isEmpty ? null : e.venueName);
    final metaStyle = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final isNew = e.isNewOn(today);
    final weekend = openThisWeekend(e, today);
    // 名前の横の札。「今 / 週末」と途中で折れないよう、文字の間を語結合子でつなぐ
    List<InlineSpan> badge(String text, Color color) => [
      const TextSpan(text: '  '),
      TextSpan(
        text: text.split('').join('\u2060'),
        style: theme.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    ];
    return InkWell(
      key: Key('event.${e.id}'),
      onTap: () => showEventSheet(context, event: e, feed: feed),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // ジャンルのアイコン (行きたい場所・予定の一覧と同じ形)
            IconTile(icon: eventGenreIcon(e.genre)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: e.title),
                        if (weekend)
                          ...badge(l.eventsThisWeekend, scheme.primary),
                        if (isNew) ...badge(l.eventsNew, scheme.tertiary),
                      ],
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 4),
                  // 会期はチケット、場所はピンの印で分ける (「・」でつながない)
                  Wrap(
                    spacing: 10,
                    runSpacing: 2,
                    children: [
                      PlaceMeta(
                        icon: Icons.local_activity_outlined,
                        text: eventPeriodLabel(l, e, today),
                        lines: 1,
                        style: metaStyle,
                        iconColor: scheme.onSurfaceVariant,
                      ),
                      if (where != null)
                        PlaceMeta(
                          icon: Icons.place_outlined,
                          text: where,
                          lines: 1,
                          style: metaStyle,
                          iconColor: scheme.onSurfaceVariant,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            EventSaveButton(event: e, feed: feed),
          ],
        ),
      ),
    );
  }
}

/// 「行きたい」。入れてあれば、ボタンの代わりに「入れました」。
class EventSaveButton extends ConsumerStatefulWidget {
  const EventSaveButton({
    super.key,
    required this.event,
    required this.feed,
    this.filled = false,
  });

  final EventItem event;
  final EventFeed feed;

  /// 塗りのボタンにする (シートの主な操作)。
  final bool filled;

  @override
  ConsumerState<EventSaveButton> createState() => _EventSaveButtonState();
}

class _EventSaveButtonState extends ConsumerState<EventSaveButton> {
  var _busy = false;

  Future<void> _save() async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref
          .read(appControllerProvider.notifier)
          .addPlaceFromEvent(widget.event, regionName: widget.feed.name);
      messenger.showSnackBar(SnackBar(content: Text(l.eventsSaved)));
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(l.eventsSaveFailed)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final data = ref.watch(appControllerProvider).requireValue;
    final saved = data.places.any((p) => p.eventId == widget.event.id);
    final key = Key('event.${widget.event.id}.save');
    if (saved) {
      return Semantics(
        key: key,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l.eventsSavedLabel,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(width: 4),
            Icon(Icons.check, size: 18, color: scheme.primary),
          ],
        ),
      );
    }
    final onPressed = _busy ? null : _save;
    return widget.filled
        ? FilledButton(
            key: key,
            style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: onPressed,
            child: Text(l.eventsSave),
          )
        // 一覧の行では、どの行にも並ぶので軽くする (細い線・ハートの印)。名前と会期を先に読めるように
        : OutlinedButton.icon(
            key: key,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              side: BorderSide(color: scheme.outline),
              visualDensity: VisualDensity.compact,
            ),
            icon: const Icon(Icons.favorite_border, size: 18),
            onPressed: onPressed,
            label: Text(l.eventsSave),
          );
  }
}

/// イベントのシート。会期・休みの日・時間・料金・予約・会場と、「公式ページを開く」「行きたい」。
Future<void> showEventSheet(
  BuildContext context, {
  required EventItem event,
  required EventFeed feed,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (_) => _EventSheet(event: event, feed: feed),
);

class _EventSheet extends StatelessWidget {
  const _EventSheet({required this.event, required this.feed});

  final EventItem event;
  final EventFeed feed;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final e = event;
    final closed = [...e.closedDates]..sort();
    final rows = <(String, String)>[
      (
        l.eventsPeriod,
        e.oneDay
            ? formatDate(l, e.startsOn)
            : l.eventsPeriodRange(
                formatDate(l, e.startsOn),
                formatDate(l, e.endsOn),
              ),
      ),
      if (closed.isNotEmpty)
        (
          l.eventsClosed,
          [for (final d in closed) formatDate(l, d)].join(l.listSeparator),
        ),
      if (e.hoursText case final h?) (l.eventsHours, h),
      if (e.priceText case final p?) (l.eventsPrice, p),
      if (e.requiresReservation case final r?)
        (
          l.eventsReservation,
          r ? l.eventsReservationRequired : l.eventsReservationNotRequired,
        ),
      if (e.venueName.isNotEmpty || e.area != null)
        (
          l.eventsVenue,
          [
            if (e.venueName.isNotEmpty) e.venueName,
            ?e.area,
          ].join(l.listSeparator),
        ),
    ];
    final url = e.url;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(e.title, style: theme.textTheme.titleLarge),
            if (e.genre case final g?) ...[
              const SizedBox(height: 4),
              Text(
                eventGenreLabel(l, g),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 12),
            for (final (label, value) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 72,
                      child: Text(
                        label,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Expanded(child: Text(value)),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            EventSaveButton(event: e, feed: feed, filled: true),
            if (url != null)
              TextButton.icon(
                key: const Key('eventSheet.official'),
                style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                icon: const Icon(Icons.open_in_new, size: 18),
                label: Text(l.eventsOpenOfficial),
                onPressed: () => launchUrl(
                  Uri.parse(url),
                  mode: LaunchMode.externalApplication,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
