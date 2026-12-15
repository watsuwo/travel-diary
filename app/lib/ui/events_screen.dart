import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/events.dart';
import '../state/app_controller.dart';
import '../state/event_controller.dart';
import 'app_mark.dart';
import 'event_settings_screen.dart';
import 'event_widgets.dart';
import 'pull_to_refresh.dart';
import 'l10n.dart';

/// 12 イベントの一覧 (docs/DESIGN.md「イベント」)。上で開催月 (今月・来月・再来月) を切り替え、ジャンルの札で絞る。
/// 2026-12-11 に「今週末」「2週間」の切り替えから替えた。今週末に開いているものは今月の先頭に札付きで出す。
/// ホームの節の「すべて見る」と、木曜の夜の通知から開く。下部タブには置かない (「探す」タブを置かない決まり)。
class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key});

  @override
  ConsumerState<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends ConsumerState<EventsScreen> {
  /// 選んでいる月の何番目か (0 は今月)。日付ではなく番目で持ち、月が替わっても今月から数える。
  var _monthIndex = 0;
  EventGenre? _genre;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final async = ref.watch(eventFeedProvider);
    final feed = async.value;
    final today = ref.watch(clockProvider)();
    final region = ref.watch(
      appControllerProvider.select((s) => s.value?.pair?.eventRegion),
    );
    return Scaffold(
      appBar: WaveAppBar(
        title: Text(
          feed == null
              ? l.eventsTitle
              : l.eventsHeading(feed.labelFor(l.localeName)),
        ),
      ),
      body: switch (async) {
        // 読めなかったら、もう一度読み込めるようにする (行き止まりにしない)
        AsyncError() when feed == null => _Message(
          key: const Key('events.loadFailed'),
          text: l.eventsLoadFailed,
          action: l.loadRetry,
          onPressed: () => ref.invalidate(eventFeedProvider),
        ),
        AsyncLoading() when feed == null => const Center(
          child: CircularProgressIndicator(),
        ),
        // 都道府県を選んでいない (通知から開いたあとで止めたなど) ときは、設定へ
        _ when feed == null && region == null => _Message(
          key: const Key('events.notSetUp'),
          text: l.eventsIntroBody,
          action: l.eventsIntroStart,
          onPressed: () => Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => const EventSettingsScreen(),
            ),
          ),
        ),
        _ when feed == null => _Message(
          key: const Key('events.empty'),
          text: l.eventsEmpty,
        ),
        _ => _list(context, feed, today),
      },
    );
  }

  Widget _list(BuildContext context, EventFeed feed, DateTime today) {
    final l = context.l10n;
    final months = eventMonths(today);
    final month = months[_monthIndex.clamp(0, months.length - 1)];
    final all = eventsFor(feed.events, today, month: month);
    // 札は、いまの範囲にあるジャンルだけ
    final genres = [
      for (final g in EventGenre.values)
        if (all.any((e) => e.genre == g)) g,
    ];
    final genre = genres.contains(_genre) ? _genre : null;
    final shown = genre == null
        ? all
        : all.where((e) => e.genre == genre).toList();
    return PullToRefresh(
      child: ListView(
        physics: refreshPhysics,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Semantics(
            label: l.eventsMonthsLabel,
            container: true,
            child: SegmentedButton<int>(
              key: const Key('events.months'),
              showSelectedIcon: false,
              segments: [
                for (final (i, m) in months.indexed)
                  ButtonSegment(
                    value: i,
                    label: Text(
                      DateFormat.MMM(l.localeName).format(m),
                      key: Key('events.month.$i'),
                    ),
                  ),
              ],
              selected: {months.indexOf(month)},
              onSelectionChanged: (v) => setState(() => _monthIndex = v.first),
            ),
          ),
          if (genres.length > 1) ...[
            const SizedBox(height: 8),
            // 札が多いので、折り返さず横にすべらせる 1 行にする (画面の端まで出す)
            SingleChildScrollView(
              key: const Key('events.genres'),
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(
                children: [
                  for (final (i, g) in genres.indexed) ...[
                    if (i > 0) const SizedBox(width: 8),
                    FilterChip(
                      key: Key('events.genre.${g.name}'),
                      label: Text(eventGenreLabel(l, g)),
                      selected: genre == g,
                      onSelected: (on) =>
                          setState(() => _genre = on ? g : null),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Text(
                l.eventsEmptyMonth,
                key: const Key('events.none'),
                textAlign: TextAlign.center,
              ),
            )
          else
            for (final (i, e) in shown.indexed) ...[
              if (i > 0) const Divider(height: 1),
              EventRow(event: e, feed: feed),
            ],
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({super.key, required this.text, this.action, this.onPressed});

  final String text;
  final String? action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, textAlign: TextAlign.center),
          if (action case final a?) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: onPressed, child: Text(a)),
          ],
        ],
      ),
    ),
  );
}
