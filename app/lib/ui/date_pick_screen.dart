import 'package:flutter_riverpod/flutter_riverpod.dart';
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
/// 相手がまだいないときは、押した日にすぐ予定に入れる (docs/DESIGN.md の「06 日付を選ぶ: この日どう？」)。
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
      appBar: AppBar(title: Text(l.datePickTitle(place.name))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l.datePickFreeDays),
          if (data.busy.isNotEmpty)
            Text(
              l.datePickUsesCalendars,
              key: const Key('datePick.usesCalendars'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          if (canAsk)
            Text(
              l.datePickChooseHint,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          const SizedBox(height: 8),
          for (final (i, d) in days.indexed)
            Card(
              child: canAsk
                  ? CheckboxListTile(
                      key: Key('datePick.suggestion$i'),
                      value: _chosen.contains(d),
                      // 3 日選んだら、ほかは選べない (外すことはできる)
                      onChanged:
                          _chosen.contains(d) ||
                              _chosen.length < Proposal.maxDates
                          ? (_) => _toggle(d)
                          : null,
                      title: Text(formatDate(l, d)),
                      subtitle: Text(formatRelative(l, d, today)),
                    )
                  : ListTile(
                      key: Key('datePick.suggestion$i'),
                      leading: const Icon(Icons.event),
                      title: Text(formatDate(l, d)),
                      subtitle: Text(formatRelative(l, d, today)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _schedule(d),
                    ),
            ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            key: const Key('datePick.other'),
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
                      onPressed: _chosen.isEmpty ? null : () => _ask(partner),
                      child: Text(l.datePickAsk(_chosen.length)),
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
