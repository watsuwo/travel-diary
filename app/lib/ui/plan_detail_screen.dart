import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/app_controller.dart';
import 'format.dart';
import 'l10n.dart';
import 'plan_timeline.dart';

/// 予定の詳しい画面。週末の案から作った予定の 3 か所を、12 週末の案と同じタイムラインで出す
/// (「この案で行く」「別の案を見る」は出さない。docs/DESIGN.md「週末の案」の「決めたこと」)。
/// 当日に開けば、時刻と寄る順が分かる。カレンダーの予定から開く。
class PlanDetailScreen extends ConsumerWidget {
  const PlanDetailScreen({super.key, required this.planId});

  final String planId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final plan = ref
        .watch(appControllerProvider)
        .requireValue
        .plans
        .where((p) => p.id == planId)
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(title: Text(l.planDetailTitle)),
      body: plan == null
          // 相手が消したとき
          ? Center(child: Text(l.planDeleted))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Text(
                  formatDate(l, plan.date),
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  plan.title,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                PlanTimeline(stops: plan.stops),
                if (plan.memo.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(plan.memo),
                ],
              ],
            ),
    );
  }
}
