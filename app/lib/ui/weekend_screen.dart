import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/weekend.dart';
import '../state/app_controller.dart';
import '../state/weekend_controller.dart';
import 'format.dart';
import 'l10n.dart';
import 'plan_timeline.dart';
import 'section_heading.dart';
import 'weekend_actions.dart';
import 'app_mark.dart';

/// 12 週末の案。1 案のタイムライン・なぜ今・予算。「この案で行く」は下に固定し、本文はその上でスクロールする
/// (docs/DESIGN.md の「12 週末の案」)。ホームのカードと、木曜の夜の通知から開く。
class WeekendScreen extends ConsumerWidget {
  const WeekendScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final weekend = ref.watch(weekendProvider);
    final today = dateOnly(ref.watch(clockProvider)());
    final s = weekend.value?.suggestion;
    final open = s != null && !s.accepted && !s.date.isBefore(today);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.weekendTitle),
        actions: [
          if (MediaQuery.sizeOf(context).width >= 360 &&
              MediaQuery.textScalerOf(context).scale(22) < 29)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: WalkingPair(PairPose.flag, width: 80),
            ),
        ],
      ),
      body: switch (weekend) {
        // 読めなかったら、もう一度読み込めるようにする (行き止まりにしない)
        AsyncError() when s == null => _Message(
          key: const Key('weekend.loadFailed'),
          text: l.weekendLoadFailed,
          action: l.loadRetry,
          onPressed: () => ref.invalidate(weekendProvider),
        ),
        AsyncLoading() when s == null => const Center(
          child: CircularProgressIndicator(),
        ),
        _ when s == null || s.date.isBefore(today) => _Message(
          key: const Key('weekend.none'),
          text: l.weekendNone,
        ),
        _ => _Body(suggestion: s),
      },
      bottomNavigationBar: open
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AcceptSuggestionButton(suggestion: s, expand: true),
                    TextButton(
                      key: const Key('weekend.skip'),
                      onPressed: () => showSkipSheet(context, s),
                      child: Text(l.weekendSkip),
                    ),
                  ],
                ),
              ),
            )
          : null,
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.suggestion});

  final WeekendSuggestion suggestion;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final s = suggestion;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Text(weekendDateLabel(l, s), style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          s.title,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        if (s.accepted) ...[
          const SizedBox(height: 8),
          Text(l.weekendAlreadyAccepted, key: const Key('weekend.accepted')),
        ],
        const SizedBox(height: 16),
        PlanTimeline(stops: s.stops),
        if (s.reasons.isNotEmpty) ...[
          SectionHeading(l.weekendWhyNow),
          for (final r in s.reasons)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Text(r),
            ),
        ],
        // 予算は分かっている料金だけ。分からなければ節ごと出さない
        if (s.budgetText case final b? when b.isNotEmpty) ...[
          SectionHeading(l.weekendBudget),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(b),
          ),
        ],
        // 出典は、日付と題のあいだに割り込まないよう、いちばん下にまとめる (2026-12-03)
        const SizedBox(height: 24),
        // 気象庁の予報を使うときは、出典を書く (crawler/src/weather.ts)
        if (s.weatherSummary case final w? when w.isNotEmpty)
          Text(
            l.weekendWeatherSource,
            key: const Key('weekend.weatherSource'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        // 駅のデータは国土数値情報 (crawler/stations/)。利用約款で、出典を書く
        Text(
          l.weekendStationSource,
          key: const Key('weekend.stationSource'),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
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
