import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/anniversary.dart' show daysUntil;
import '../domain/models.dart';
import '../domain/planning.dart';
import '../state/app_controller.dart';
import 'app_mark.dart';
import 'diary_calendar.dart';
import 'format.dart';
import 'l10n.dart';
import 'ticket.dart';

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
    final busy = {for (final p in data.plans) ...p.days, ...data.busyDays};
    // イベントから入れた場所は、会期の始まりから終わりまでの日だけ
    final suggestions = suggestDates(
      today,
      busy,
      from: place.startsOn,
      until: place.endsOn,
    );
    final planned = upcomingPlanAt(data.plans, place.id, today);
    final l = context.l10n;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: WaveAppBar(title: Text(l.datePickTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // どの場所の日を選んでいるか (見出しが長くならないよう、名前はここに出す)
          Text(place.name, style: theme.textTheme.titleLarge),
          if (planned != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                l.datePickAlreadyPlanned(formatPlanDates(l, planned)),
                key: const Key('datePick.alreadyPlanned'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          const SizedBox(height: 16),
          Text(l.datePickFreeDays, style: theme.textTheme.titleMedium),
          if (data.busy.isNotEmpty)
            Text(
              l.datePickUsesCalendars,
              key: const Key('datePick.usesCalendars'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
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
                // 会期がまだ始まっていなければ、始まりの日から選ぶ
                initial: switch (place.startsOn) {
                  final s? when s.isAfter(today) => s,
                  _ => today,
                },
                first: switch (place.startsOn) {
                  final s? when s.isAfter(today) => s,
                  _ => DateTime(today.year - 1),
                },
                last: place.endsOn ?? DateTime(today.year + 3),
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

/// 候補の日。左に日付を数字の書体で大きく (12.6 と曜日)、右にあと何日。押すとその日で予定に入れる。
/// 押して決めるものなので、切符の面のカード (細い縁、角の丸み 6) にのせる。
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
    final scheme = Theme.of(context).colorScheme;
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
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: TicketDate(day, size: 34),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  DaysLeft(daysUntil(day, today)),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
