import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/planning.dart';
import '../state/app_controller.dart';
import 'diary_calendar.dart';
import 'format.dart';
import 'l10n.dart';

/// 06 日付を選ぶ。予定の入っていない週末を 3 つ提案する。
/// ふたりそれぞれの「予定あり」(端末カレンダーの読み取りをオンにした人の分) も除く。
/// 日を押すと、その日で予定に入れる (決めるのはふたりの会話で。相手には予定の通知が届く)。
/// 押しまちがえたときのために、入れたあとの知らせに「元に戻す」を置く。
/// その場所にもう予定があれば、その日を書いておく (同じ場所に予定を重ねないように)。
class DatePickScreen extends ConsumerWidget {
  const DatePickScreen({super.key, required this.place});

  final Place place;

  Future<void> _schedule(
    BuildContext context,
    WidgetRef ref,
    DateTime date,
  ) async {
    final controller = ref.read(appControllerProvider.notifier);
    final plan = await controller.addPlan(
      title: place.name,
      date: date,
      fromPlace: place,
    );
    if (!context.mounted) return;
    final l = context.l10n;
    // 続けて予定に入れたら、前の知らせは閉じて最後の 1 つだけ出す (積み重ねると、古い予定の「元に戻す」が残る)
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l.datePickScheduled(formatDate(l, date), place.name)),
          action: SnackBarAction(
            key: const Key('datePick.undo'),
            label: l.commonUndo,
            onPressed: () => controller.deletePlan(plan.id),
          ),
        ),
      );
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final today = ref.watch(clockProvider)();
    // ふたりの予定と、ふたりそれぞれの「予定あり」(端末カレンダー) の日を除く
    final busy = {for (final p in data.plans) p.date, ...data.busyDays};
    final suggestions = suggestDates(today, busy);
    final planned = upcomingPlanAt(data.plans, place.id, today);
    final l = context.l10n;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l.datePickTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // どの場所の日を選んでいるか (見出しが長くならないよう、名前はここに出す)
          Row(
            children: [
              Icon(placeTagIcon(place.tag), color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(place.name, style: theme.textTheme.titleLarge),
              ),
            ],
          ),
          if (planned != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                l.datePickAlreadyPlanned(formatDate(l, planned.date)),
                key: const Key('datePick.alreadyPlanned'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          const SizedBox(height: 16),
          Text(l.datePickFreeDays, style: theme.textTheme.titleMedium),
          if (data.busy.isNotEmpty)
            Text(
              l.datePickUsesCalendars,
              key: const Key('datePick.usesCalendars'),
              style: theme.textTheme.bodySmall,
            ),
          const SizedBox(height: 8),
          for (final (i, d) in suggestions.indexed)
            _DayTile(
              key: Key('datePick.suggestion$i'),
              day: d,
              today: today,
              onTap: () => _schedule(context, ref, d),
            ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            key: const Key('datePick.other'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            icon: const Icon(Icons.calendar_month),
            label: Text(l.datePickOther),
            onPressed: () async {
              final picked = await pickDiaryDate(
                context,
                today: today,
                initial: today,
                first: DateTime(today.year - 1),
                last: DateTime(today.year + 3),
              );
              if (picked != null && context.mounted) {
                await _schedule(context, ref, dateOnly(picked));
              }
            },
          ),
        ],
      ),
    );
  }
}

/// 候補の日。左に日付を大きく (月・日・曜日)、右に「あと◯日」。押すとその日で予定に入れる。
class _DayTile extends StatelessWidget {
  const _DayTile({
    super.key,
    required this.day,
    required this.today,
    required this.onTap,
  });

  final DateTime day;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locale = l.localeName;
    final small = theme.textTheme.labelSmall?.copyWith(
      color: scheme.onSecondaryContainer,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Semantics(
        button: true,
        label: '${formatDate(l, day)}、${formatRelative(l, day, today)}',
        excludeSemantics: true,
        child: Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Container(
                    width: 56,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        Text(DateFormat.MMM(locale).format(day), style: small),
                        Text(
                          DateFormat.d(locale).format(day).replaceAll('日', ''),
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: scheme.primary,
                            height: 1.1,
                          ),
                        ),
                        Text(DateFormat.E(locale).format(day), style: small),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formatDate(l, day),
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          formatRelative(l, day, today),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Icon(
                      Icons.chevron_right,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
