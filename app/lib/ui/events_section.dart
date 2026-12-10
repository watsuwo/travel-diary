import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/event_service.dart';
import '../data/hint_store.dart';
import '../domain/events.dart';
import '../state/app_controller.dart';
import '../state/event_controller.dart';
import 'event_settings_screen.dart';
import 'event_widgets.dart';
import 'events_screen.dart';
import 'l10n.dart';

/// ホームのイベントの節 (docs/DESIGN.md「イベント」の「02 ホームの節」)。次のおでかけの下に置く。
/// 都道府県を選んでいれば 3 件まで、まだなら「近くのイベントを受け取る」。出せるものがなければ出さない。
/// カードにのせず、上に区切りの線を引いた地の上に置く (今日の質問と同じ形)。
class EventsHomeSection extends ConsumerWidget {
  const EventsHomeSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(eventServiceProvider) == null) return const SizedBox.shrink();
    final data = ref.watch(appControllerProvider).requireValue;
    final pair = data.pair;
    if (pair == null || pair.isUnpaired) return const SizedBox.shrink();
    final today = ref.watch(clockProvider)();
    if (pair.eventRegion == null) {
      ref.watch(dismissedHintsProvider); // 閉じたらすぐ消す
      final snoozed = ref
          .read(dismissedHintsProvider.notifier)
          .isSnoozed(eventsIntroHint, today);
      return snoozed ? const SizedBox.shrink() : const _Intro();
    }
    final feed = ref.watch(eventFeedProvider).value;
    if (feed == null) return const SizedBox.shrink();
    final events = homeEvents(feed.events, today);
    if (events.isEmpty) return const SizedBox.shrink();
    final l = context.l10n;
    final region = feed.labelFor(l.localeName);
    return _Section(
      key: const Key('home.events'),
      children: [
        Row(
          children: [
            Expanded(child: _label(context, l.eventsHeading(region))),
            TextButton(
              key: const Key('home.events.all'),
              style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const EventsScreen()),
              ),
              child: Text(l.eventsSeeAll),
            ),
          ],
        ),
        for (final (i, e) in events.indexed) ...[
          if (i > 0) const Divider(height: 1),
          EventRow(event: e, feed: feed),
        ],
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [const Divider(height: 1), ...children],
    ),
  );
}

/// 節の小さな見出し (「東京都のイベント」)。
Widget _label(BuildContext context, String text) {
  final theme = Theme.of(context);
  return Semantics(
    header: true,
    child: Text(
      text,
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

/// 近くのイベントを受け取る。「あとで」で閉じたら 7 日のあいだ出さず、2 回閉じたらもう出さない。
class _Intro extends ConsumerWidget {
  const _Intro();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return _Section(
      key: const Key('home.eventsIntro'),
      children: [
        const SizedBox(height: 14),
        Text(l.eventsIntroTitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          l.eventsIntroBody,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          children: [
            TextButton(
              key: const Key('home.eventsIntro.later'),
              style: TextButton.styleFrom(
                foregroundColor: theme.colorScheme.onSurfaceVariant,
                minimumSize: const Size(0, 44),
              ),
              onPressed: () => ref
                  .read(dismissedHintsProvider.notifier)
                  .snooze(eventsIntroHint, ref.read(clockProvider)()),
              child: Text(l.eventsIntroLater),
            ),
            FilledButton(
              key: const Key('home.eventsIntro.start'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const EventSettingsScreen(),
                ),
              ),
              child: Text(l.eventsIntroStart),
            ),
          ],
        ),
      ],
    );
  }
}
