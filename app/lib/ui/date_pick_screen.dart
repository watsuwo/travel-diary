import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/planning.dart';
import '../state/app_controller.dart';
import 'format.dart';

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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${formatDate(date)} に「${place.name}」を予定に入れました')),
    );
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final today = ref.watch(clockProvider)();
    final busy = {for (final p in data.plans) p.date};
    final suggestions = suggestDates(today, busy);

    return Scaffold(
      appBar: AppBar(title: Text('「${place.name}」にいつ行く？')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('予定の入っていない日'),
          const SizedBox(height: 8),
          for (final (i, d) in suggestions.indexed)
            Card(
              child: ListTile(
                key: Key('datePick.suggestion$i'),
                leading: const Icon(Icons.event),
                title: Text(formatDate(d)),
                subtitle: Text(formatRelative(d, today)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _schedule(context, ref, d),
              ),
            ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            icon: const Icon(Icons.calendar_month),
            label: const Text('ほかの日を選ぶ'),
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
