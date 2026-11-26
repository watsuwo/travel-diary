import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/planning.dart';
import '../state/app_controller.dart';
import 'format.dart';
import 'l10n.dart';

/// 06 日付を選ぶ。予定の入っていない週末を 3 つ提案する。
/// ふたりそれぞれの「予定あり」(端末カレンダーの読み取りをオンにした人の分) も除く。
///
/// 相手がいるときは、候補を押して選び (3 日まで)、相手に「この日どう？」と聞く。1 日だけなら聞かずに決めてもよい。
/// 相手がまだいないときは、押した日にすぐ予定に入れる (docs/DESIGN.md の「06 日付を選ぶ: 行く日の相談」)。
class DatePickScreen extends ConsumerStatefulWidget {
  const DatePickScreen({super.key, required this.place});

  final Place place;

  @override
  ConsumerState<DatePickScreen> createState() => _DatePickScreenState();
}

class _DatePickScreenState extends ConsumerState<DatePickScreen> {
  final _chosen = <DateTime>{};

  /// 「ほかの日を選ぶ」で足した日 (候補に並べる)。
  final _extra = <DateTime>{};

  Place get place => widget.place;

  Future<void> _schedule(DateTime date) async {
    await ref
        .read(appControllerProvider.notifier)
        .addPlan(title: place.name, date: date, fromPlace: place);
    if (!mounted) return;
    final l = context.l10n;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l.datePickScheduled(formatDate(l, date), place.name)),
      ),
    );
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Future<void> _ask(String partner) async {
    await ref
        .read(appControllerProvider.notifier)
        .proposeDates(place: place, dates: _chosen.toList());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.datePickAsked(partner))),
    );
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  void _toggle(DateTime d) => setState(() {
    if (_chosen.contains(d)) {
      _chosen.remove(d);
    } else if (_chosen.length < Proposal.maxDates) {
      _chosen.add(d);
    }
  });

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appControllerProvider).requireValue;
    final today = ref.watch(clockProvider)();
    // ふたりの予定と、ふたりそれぞれの「予定あり」(端末カレンダー) の日を除く
    final busy = {for (final p in data.plans) p.date, ...data.busyDays};
    final suggestions = suggestDates(today, busy);
    final l = context.l10n;
    final pair = data.pair;
    final partnerId = pair?.partnerOf(data.uid);
    // 相手がいて、解除していなければ「この日どう？」と聞ける
    final canAsk = pair != null && partnerId != null && !pair.isUnpaired;
    final partner = pair?.names[partnerId] ?? l.placePartnerFallback;
    final days = [
      ...suggestions,
      ...(_extra.where((d) => !suggestions.contains(d)).toList()..sort()),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(l.datePickTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // どの場所の日を選んでいるか (見出しが長くならないよう、名前はここに出す)
          Row(
            children: [
              Icon(
                placeTagIcon(place.tag),
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  place.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            l.datePickFreeDays,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (data.busy.isNotEmpty)
            Text(
              l.datePickUsesCalendars,
              key: const Key('datePick.usesCalendars'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          if (canAsk)
            Text(
              l.datePickChooseHint(partner),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          const SizedBox(height: 8),
          for (final (i, d) in days.indexed)
            _DayTile(
              key: Key('datePick.suggestion$i'),
              day: d,
              today: today,
              // 聞けるときは選ぶ (3 日まで。選んだものは外せる)。聞けないときは押すと予定にする
              checked: canAsk ? _chosen.contains(d) : null,
              onTap: !canAsk
                  ? () => _schedule(d)
                  : _chosen.contains(d) || _chosen.length < Proposal.maxDates
                  ? () => _toggle(d)
                  : null,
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
              final picked = await showDatePicker(
                context: context,
                initialDate: today,
                firstDate: DateTime(today.year - 1),
                lastDate: DateTime(today.year + 3),
              );
              if (picked == null || !mounted) return;
              final day = dateOnly(picked);
              if (canAsk) {
                setState(() {
                  _extra.add(day);
                  if (_chosen.length < Proposal.maxDates) _chosen.add(day);
                });
              } else {
                await _schedule(day);
              }
            },
          ),
        ],
      ),
      bottomNavigationBar: canAsk
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton(
                      key: const Key('datePick.ask'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: _chosen.isEmpty ? null : () => _ask(partner),
                      child: Text(l.datePickAsk(_chosen.length, partner)),
                    ),
                    TextButton(
                      key: const Key('datePick.decide'),
                      onPressed: _chosen.length == 1
                          ? () => _schedule(_chosen.single)
                          : null,
                      child: Text(l.datePickDecide),
                    ),
                  ],
                ),
              ),
            )
          : null,
    );
  }
}

/// 候補の日。左に日付を大きく (月・日・曜日)、右に「あと◯日」。
/// [checked] が null なら押すと予定にする行 (右に矢印)、そうでなければ選ぶ行 (右にチェック)。
class _DayTile extends StatelessWidget {
  const _DayTile({
    super.key,
    required this.day,
    required this.today,
    required this.checked,
    required this.onTap,
  });

  final DateTime day;
  final DateTime today;
  final bool? checked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final on = checked ?? false;
    final locale = l.localeName;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Semantics(
        button: checked == null,
        checked: checked,
        enabled: onTap != null,
        label: '${formatDate(l, day)}、${formatRelative(l, day, today)}',
        excludeSemantics: true,
        child: Material(
          color: on ? scheme.secondaryContainer : scheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: on ? scheme.primary : scheme.outlineVariant,
              width: on ? 2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Opacity(
              opacity: onTap == null ? 0.5 : 1,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: on ? scheme.primary : scheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        children: [
                          Text(
                            DateFormat.MMM(locale).format(day),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: on
                                  ? scheme.onPrimary
                                  : scheme.onSecondaryContainer,
                            ),
                          ),
                          Text(
                            DateFormat.d(locale)
                                .format(day)
                                .replaceAll('日', ''),
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: on ? scheme.onPrimary : scheme.primary,
                              height: 1.1,
                            ),
                          ),
                          Text(
                            DateFormat.E(locale).format(day),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: on
                                  ? scheme.onPrimary
                                  : scheme.onSecondaryContainer,
                            ),
                          ),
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
                        checked == null
                            ? Icons.chevron_right
                            : on
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        color: checked == null || !on
                            ? scheme.onSurfaceVariant
                            : scheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
