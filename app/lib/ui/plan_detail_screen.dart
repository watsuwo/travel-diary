import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/app_controller.dart';
import 'confirm.dart';
import 'l10n.dart';
import 'plan_timeline.dart';
import 'ticket.dart';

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
    final plan = ref.watch(appControllerProvider).requireValue.planById(planId);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.planDetailTitle),
        actions: [
          if (plan != null)
            IconButton(
              key: const Key('planDetail.delete'),
              tooltip: l.commonDeleteTooltip,
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final navigator = Navigator.of(context);
                final controller = ref.read(appControllerProvider.notifier);
                if (await confirmDelete(
                  context,
                  title: l.calendarDeletePlanTitle(plan.title),
                  body: l.calendarDeletePlanConfirm,
                )) {
                  navigator.pop();
                  await controller.deletePlan(plan.id);
                }
              },
            ),
        ],
      ),
      body: plan == null
          // 相手が消したとき
          ? Center(child: Text(l.planDeleted))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                // 日付は切符と同じく、数字の書体で大きく (読み上げは「5月4日(土)」)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  // 文字を大きくしても横にはみ出さないよう、幅に収まらなければ縮める
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: TicketDate(plan.date, size: 28),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  plan.title,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                const Divider(),
                const SizedBox(height: 12),
                PlanTimeline(stops: plan.stops),
              ],
            ),
    );
  }
}
