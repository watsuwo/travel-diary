import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/map_links.dart';
import '../state/app_controller.dart';
import '../state/plan_sync_controller.dart';
import 'app_mark.dart';
import 'delete_actions.dart';
import 'format.dart';
import 'l10n.dart';
import 'more_menu.dart';
import 'place_detail_screen.dart';
import 'plan_sheet.dart';
import 'section_heading.dart';

/// 07 予定の詳細 (docs/DESIGN.md「07 予定の詳細と地図アプリ」)。
/// 日付と時刻・題・行く場所 (地図と住所、「地図で見る」「経路」) を見る。編集と削除は右上の「⋯」から。
class PlanDetailScreen extends ConsumerWidget {
  const PlanDetailScreen({super.key, required this.planId});

  final String planId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final plan = data.planById(planId);
    final l = context.l10n;
    if (plan == null) {
      return Scaffold(
        appBar: WaveAppBar(title: Text(l.tabCalendar)),
        body: Center(child: Text(l.planDeleted)),
      );
    }
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final places = [for (final id in plan.placeIds) ?data.placeById(id)];
    final MapTarget addressOnly = (
      name: plan.title,
      address: plan.address,
      location: null,
    );
    final when = [formatPlanDates(l, plan), ?plan.startTime].join('  ');

    return Scaffold(
      appBar: WaveAppBar(
        title: Text(l.tabCalendar),
        actions: [
          if (MediaQuery.sizeOf(context).width >= 360 &&
              MediaQuery.textScalerOf(context).scale(22) < 29)
            const WalkingPair(PairPose.flag, width: 80),
          MoreMenu(
            keyPrefix: 'planDetail',
            onEdit: () => showPlanSheet(context, editing: plan),
            onDelete: () async {
              if (await confirmDeletePlan(context, ref, plan) &&
                  context.mounted) {
                Navigator.of(context).pop();
              }
            },
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
          children: [
            Text(
              when,
              key: const Key('planDetail.when'),
              style: theme.textTheme.titleMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              plan.title,
              key: const Key('planDetail.title'),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            // 端末のカレンダーから写している予定 (写した端末だけで分かる。07 予定の同期)
            if (ref.watch(
              planSyncProvider.select((s) => s.isSynced(plan.id)),
            )) ...[
              const SizedBox(height: 8),
              Row(
                key: const Key('planDetail.synced'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.sync, size: 18, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l.planSyncDetailNote,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (places.isNotEmpty) ...[
              SectionHeading(l.planDetailPlaces),
              for (final place in places) ...[
                PlaceLocationCard(
                  place: place,
                  onOpenPlace: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PlaceDetailScreen(placeId: place.id),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ] else if (plan.address.isNotEmpty) ...[
              SectionHeading(l.planDetailPlaces),
              _AddressCard(target: addressOnly),
            ],
          ],
        ),
      ),
    );
  }
}

/// 行きたい場所を選ばず、住所だけある予定の場所。住所と「地図で見る」「経路」。
class _AddressCard extends ConsumerWidget {
  const _AddressCard({required this.target});

  final MapTarget target;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final openMap = ref.read(mapOpenerProvider);
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Text(
              target.address,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Wrap(
              spacing: 4,
              children: [
                TextButton.icon(
                  key: const Key('planDetail.openMap'),
                  icon: const Icon(Icons.map_outlined),
                  label: Text(l.placeOpenMap),
                  onPressed: () => openMap(target),
                ),
                TextButton.icon(
                  key: const Key('planDetail.route'),
                  icon: const Icon(Icons.directions_outlined),
                  label: Text(l.placeRoute),
                  onPressed: () => openMap(target, route: true),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
