import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/map_links.dart';
import '../domain/models.dart';
import '../state/app_controller.dart';
import '../state/place_visits.dart';
import '../state/plan_sync_controller.dart';
import 'app_mark.dart';
import 'delete_actions.dart';
import 'format.dart';
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'memory_detail_screen.dart';
import 'memory_photo.dart';
import 'more_menu.dart';
import 'place_detail_screen.dart';
import 'plan_sheet.dart';
import 'section_heading.dart';

/// 07 予定の詳細 (docs/DESIGN.md「07 予定の詳細と地図アプリ」「予定の詳細で、前と後にすること」)。
/// 日付と時刻 (今日からの近さ)・題・だれが入れたか・メモ・行く場所 (地図と住所、「地図で見る」「経路」) を見る。
/// 予定が始まったら、思い出にする (または「行かなかった」)。思い出にしたら、その思い出を開ける。
/// 編集と削除は右上の「⋯」から。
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
    final today = dateOnly(ref.watch(clockProvider)());
    final places = [for (final id in plan.placeIds) ?data.placeById(id)];
    final memories = [
      for (final m in data.memories)
        if (m.planId == plan.id) m,
    ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    // 個人の予定は思い出にしない (おでかけではないので)
    final started = !plan.personal && !plan.date.isAfter(today);
    final skipped = ref.watch(skippedPlanIdsProvider).contains(plan.id);
    // 期間のあいだは「今日」。それ以外は初日からの近さ
    final relative = plan.covers(today)
        ? l.relativeToday
        : formatRelative(l, plan.date, today);
    final addedBy = plan.createdBy == data.uid
        ? l.addedByMe
        : data.pair?.names[plan.createdBy] ?? l.placePartnerFallback;
    void makeMemory() => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => MakeMemoryScreen(fromPlan: plan)),
    );
    final MapTarget addressOnly = (
      name: plan.title,
      address: plan.address,
      location: null,
    );
    final when = l.dateWithRelative(
      [formatPlanDates(l, plan), ?plan.startTime].join('  '),
      relative,
    );

    return Scaffold(
      appBar: WaveAppBar(
        title: Text(l.tabCalendar),
        actions: [
          if (MediaQuery.sizeOf(context).width >= 360 &&
              MediaQuery.textScalerOf(context).scale(22) < 29)
            const WalkingPair(PairPose.flag, width: 80),
          // 相手の個人の予定は、直せない・消せない (持ち主だけ)
          if (plan.editableBy(data.uid))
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
            const SizedBox(height: 4),
            // 個人の予定は「さきの予定」、ふたりの予定は「さきが追加」
            Text(
              personalPlanLabel(l, data, plan) ?? l.planAddedBy(addedBy),
              key: const Key('planDetail.addedBy'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            // 予定が始まったら、思い出にする。作った思い出があれば、それを出す
            if (memories.isNotEmpty) ...[
              SectionHeading(l.planDetailMemory),
              for (final m in memories)
                _MemoryCard(
                  key: Key('planDetail.memory.${m.id}'),
                  memory: m,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => MemoryDetailScreen(memoryId: m.id),
                    ),
                  ),
                ),
            ] else if (started && skipped) ...[
              const SizedBox(height: 16),
              Row(
                key: const Key('planDetail.skipped'),
                children: [
                  Expanded(
                    child: Text(
                      l.planDetailSkipped,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  TextButton(
                    key: const Key('planDetail.makeMemory'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: makeMemory,
                    child: Text(l.homeMakeMemoryDo),
                  ),
                ],
              ),
            ] else if (started) ...[
              const SizedBox(height: 16),
              _MakeMemoryCard(
                onMake: makeMemory,
                onSkip: () => ref
                    .read(appControllerProvider.notifier)
                    .setPlanSkipped(plan.id),
              ),
            ],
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
            // メモ (持ち物・待ち合わせなど)。長押しで写せる
            if (plan.memo.isNotEmpty) ...[
              SectionHeading(l.planDetailMemo),
              SelectableText(
                plan.memo,
                key: const Key('planDetail.memo'),
                style: theme.textTheme.bodyLarge,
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
            ] else if (!plan.personal) ...[
              // 行く場所も住所もない予定 (取り込んだ予定など) は、行きたい場所から選べるようにする。
              // 個人の予定は行きたい場所を付けないので出さない (相手の個人の予定は直せもしない)
              SectionHeading(l.planDetailPlaces),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  key: const Key('planDetail.addPlace'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.add_location_alt_outlined),
                  label: Text(l.planDetailAddPlace),
                  onPressed: () => showPlanSheet(context, editing: plan),
                ),
              ),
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

/// 「思い出にする？」のカード。予定が始まってから、思い出にするまで (「行かなかった」を押すまで) 出す。
class _MakeMemoryCard extends StatelessWidget {
  const _MakeMemoryCard({required this.onMake, required this.onSkip});

  final VoidCallback onMake;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return Card(
      key: const Key('planDetail.makeMemoryCard'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l.planDetailMakeMemoryTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(l.planDetailMakeMemoryBody),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  key: const Key('planDetail.makeMemory'),
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: Text(l.homeMakeMemoryDo),
                  onPressed: onMake,
                ),
                TextButton(
                  key: const Key('planDetail.skipMemory'),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: onSkip,
                  child: Text(l.homeMakeMemorySkip),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// この予定から作った思い出。最初の写真 (なければ写真の印)・題・写真の枚数。押すと思い出の詳細。
class _MemoryCard extends StatelessWidget {
  const _MemoryCard({super.key, required this.memory, required this.onTap});

  final Memory memory;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox.square(
            dimension: 56,
            child: memory.photos.isEmpty
                ? ColoredBox(
                    color: scheme.surfaceContainerHighest,
                    child: Icon(
                      Icons.photo_outlined,
                      color: scheme.onSurfaceVariant,
                    ),
                  )
                : MemoryPhoto(memory.photos.first),
          ),
        ),
        title: Text(memory.title),
        subtitle: memory.photos.isEmpty
            ? null
            : Text(l.memoriesPhotoCount(memory.photos.length)),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
