import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/planning.dart';
import '../state/app_controller.dart';
import 'format.dart';
import 'l10n.dart';

/// 06 日付を選ぶ。予定の入っていない週末を 3 つ提案する。
/// 相手の「予定あり」(端末カレンダー) の重ね合わせは、サーバーとつないだあとに足す。
class DatePickScreen extends ConsumerWidget {
  const DatePickScreen({super.key, required this.place});

  final Place place;

  Future<void> _schedule(
    BuildContext context,
    WidgetRef ref,
    DateTime date,
  ) async {
    await ref
        .read(appControllerProvider.notifier)
        .addPlan(title: place.name, date: date, fromPlace: place);
    if (!context.mounted) return;
    final l = context.l10n;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l.datePickScheduled(formatDate(l, date), place.name)),
      ),
    );
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final today = ref.watch(clockProvider)();
    final busy = {for (final p in data.plans) p.date};
    final suggestions = suggestDates(today, busy);
    final l = context.l10n;

    return Scaffold(
      appBar: AppBar(title: Text(l.datePickTitle(place.name))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l.datePickFreeDays),
          const SizedBox(height: 8),
          for (final (i, d) in suggestions.indexed)
            Card(
              child: ListTile(
                key: Key('datePick.suggestion$i'),
                leading: const Icon(Icons.event),
                title: Text(formatDate(l, d)),
                subtitle: Text(formatRelative(l, d, today)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _schedule(context, ref, d),
              ),
            ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            icon: const Icon(Icons.calendar_month),
            label: Text(l.datePickOther),
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: today,
                firstDate: DateTime(today.year - 1),
                lastDate: DateTime(today.year + 3),
              );
              if (picked != null && context.mounted) {
                await _schedule(context, ref, picked);
              }
            },
          ),
        ],
      ),
    );
  }
}
