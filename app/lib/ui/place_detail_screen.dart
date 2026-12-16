import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/map_links.dart';
import '../domain/memory_views.dart';
import '../domain/models.dart';
import '../domain/place_preview.dart';
import '../domain/planning.dart';
import '../state/app_controller.dart';
import '../state/place_visits.dart';
import 'app_mark.dart';
import 'date_pick_screen.dart';
import 'delete_actions.dart';
import 'format.dart';
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'map_pick_screen.dart';
import 'map_view.dart';
import 'memory_detail_screen.dart';
import 'more_menu.dart';
import 'memory_photo.dart';
import 'plan_detail_screen.dart';
import 'place_row.dart';
import 'save_place_sheet.dart';
import 'section_heading.dart';
import 'theme.dart';
import 'ticket.dart';

/// 05 場所詳細 (docs/DESIGN.md「05 場所詳細」)。
/// 上から、ここでの思い出の写真 (あれば)・名前とタグ・だれがいつ保存したか・予定と行った日 (まだ思い出にしていなければ「思い出にする」)・場所 (地図と住所)・
/// 保存元のページ・ここでの思い出を並べる。下のボタンは、予定がなければ「この日行く」、あれば「予定を見る」。
class PlaceDetailScreen extends ConsumerWidget {
  const PlaceDetailScreen({super.key, required this.placeId});

  final String placeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final place = data.placeById(placeId);
    final l = context.l10n;
    if (place == null) {
      return Scaffold(
        appBar: WaveAppBar(title: Text(l.tabPlaces)),
        body: Center(child: Text(l.placeDeleted)),
      );
    }
    final pair = data.pair!;
    final savedBy = pair.names[place.addedBy] ?? l.placePartnerFallback;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final today = ref.watch(clockProvider)();
    final planned = upcomingPlanAt(data.plans, place.id, today);
    // 行った日は、思い出の日と過ぎた予定の日 (「行かなかった」を押した予定は除く)
    final skipped = ref.watch(skippedPlanIdsProvider);
    final visits = visitDates(
      data.plans,
      data.memories,
      place.id,
      today,
      skipped: skipped,
    );
    final visited = visits.firstOrNull;
    // 過ぎた予定をまだ思い出にしていなければ、「思い出にする」を出す
    final awaiting = pastPlanAwaitingMemory(
      data.plans,
      data.memories,
      place.id,
      today,
      skipped: skipped,
    );
    // ここでの思い出 (新しい順)
    final memories = newestFirst([
      for (final m in data.memories)
        if (m.placeIds.contains(place.id)) m,
    ]);
    final source = webUrl(place.url);

    return Scaffold(
      // 見出しは、思い出の詳細と同じく、開いたタブの名前とふたり (前は題がなく、地の名前が見出しのすぐ下に詰まっていた。2026-12-11)
      appBar: WaveAppBar(
        title: Text(l.tabPlaces),
        actions: [
          if (MediaQuery.sizeOf(context).width >= 360 &&
              MediaQuery.textScalerOf(context).scale(22) < 29)
            const WalkingPair(PairPose.search, width: 80),
          MoreMenu(
            keyPrefix: 'place',
            onEdit: () => showSavePlaceSheet(context, editing: place),
            onDelete: () async {
              if (await confirmDeletePlace(context, ref, place) &&
                  context.mounted) {
                Navigator.of(context).pop();
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          // 名前とタグ、だれがいつ保存したか。頭のアイコンとタグの札は、一覧の行と同じ形にする
          // (一覧から開いたとき、同じ場所だと分かるように)
          Row(
            children: [
              PlaceTagTile(tag: place.tag),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  place.name,
                  key: const Key('place.name'),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // タグは札、会期と保存した人は印で分けて並べる (一覧の行と同じ)
          Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (place.tag case final tag?)
                PlaceTagBadge(
                  key: const Key('place.tag'),
                  label: placeTagLabel(l, tag),
                ),
              if (placeEventPeriodText(l, place, today) case final period?)
                PlaceMeta(
                  key: const Key('place.period'),
                  icon: Icons.local_activity_outlined,
                  text: period,
                  lines: 2,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  iconColor: scheme.onSurfaceVariant,
                ),
              PlaceMeta(
                key: const Key('place.savedBy'),
                icon: Icons.person_outline,
                text: l.placeSavedByOn(
                  savedBy,
                  formatDateNear(l, place.createdAt, today),
                ),
                lines: 2,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                iconColor: scheme.onSurfaceVariant,
              ),
            ],
          ),
          // 予定と行った日。カードにのせず、地の上に区切りの線で並べる。予定は右にあと何日
          if (planned != null || visited != null) ...[
            const SizedBox(height: 12),
            const Divider(),
            Column(
              children: [
                if (planned != null)
                  ListTile(
                    key: const Key('place.planned'),
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.event_outlined, color: scheme.primary),
                    title: Text(
                      l.placeStatusPlanned(formatPlanDates(l, planned)),
                    ),
                    subtitle: planned.startTime == null
                        ? null
                        : Text(
                            planned.startTime!,
                            style: AppTheme.numerals(
                              17,
                              color: scheme.onSurfaceVariant,
                              weight: FontWeight.w500,
                            ),
                          ),
                    trailing: DaysLeft(planDaysUntil(planned, today)),
                  ),
                if (planned != null && visited != null) const Divider(),
                if (visited != null)
                  ListTile(
                    key: const Key('place.visited'),
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.check_circle_outline,
                      color: scheme.primary,
                    ),
                    title: Text(
                      l.placeStatusVisited(formatDateNear(l, visited, today)),
                    ),
                    subtitle: visits.length > 1
                        ? Text(l.placeVisitCount(visits.length))
                        : null,
                    trailing: awaiting == null
                        ? null
                        : TextButton(
                            key: const Key('place.makeMemory'),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    MakeMemoryScreen(fromPlan: awaiting),
                              ),
                            ),
                            child: Text(l.calendarMakeMemoryTooltip),
                          ),
                  ),
              ],
            ),
            const Divider(),
          ],
          // 場所: 地図と住所。位置がなければ、地図で決めるよう案内する
          SectionHeading(l.placeAddressHeading),
          PlaceLocationCard(place: place),
          // 保存元のページ (http・https の URL だけを開く。相手が書いた値なので、ほかのアプリを動かす URL は開かない)
          if (source != null) ...[
            SectionHeading(l.placeSourceHeading),
            // カードにのせず、地の上に 1 行で (印は丸の面で囲まない)
            ListTile(
              key: const Key('place.source'),
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.link, color: scheme.primary),
              title: Text(source.host.replaceFirst(RegExp(r'^www\.'), '')),
              subtitle: Text(
                source.toString(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Icon(Icons.open_in_new, color: scheme.onSurfaceVariant),
              onTap: () =>
                  launchUrl(source, mode: LaunchMode.externalApplication),
            ),
          ],
          // ここでの思い出
          if (memories.isNotEmpty) ...[
            SectionHeading(l.placeMemoriesHeading),
            for (final (i, m) in memories.indexed) ...[
              if (i > 0) const Divider(),
              _MemoryRow(memory: m, today: today),
            ],
          ],
        ],
      ),
      // 行った場所 (予定はなく、行ったことがある) には「この日行く」を出さない。「行った」と並ぶと矛盾して見えるため
      // (2026-12-10)。もう一度行くときは、カレンダーの「追加」で予定を作り、この場所を選ぶ
      // 会期が過ぎたイベントも、もう予定にできないので出さない
      bottomNavigationBar:
          planned == null && (visited != null || place.endedBy(today))
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: planned == null
                    ? FilledButton.icon(
                        key: const Key('place.schedule'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                        ),
                        icon: const Icon(Icons.event_available),
                        label: Text(l.placeSchedule),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => DatePickScreen(place: place),
                          ),
                        ),
                      )
                    // 予定があれば、その予定の詳細を開く (同じ場所に予定を重ねない)
                    : FilledButton.icon(
                        key: const Key('place.viewPlan'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                        ),
                        icon: const Icon(Icons.event),
                        label: Text(l.placeViewPlan),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                PlanDetailScreen(planId: planned.id),
                          ),
                        ),
                      ),
              ),
            ),
    );
  }
}

/// 場所のカード。位置があれば地図と住所と「地図で見る」「経路」「位置を変更」、なければ案内と「地図で位置を決める」。
/// 予定の詳細では [onOpenPlace] を渡し、上に名前 (押すと場所の詳細) を出して、「位置を変更」は出さない。
class PlaceLocationCard extends ConsumerWidget {
  const PlaceLocationCard({super.key, required this.place, this.onOpenPlace});

  final Place place;
  final VoidCallback? onOpenPlace;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final location = place.location;
    final MapTarget target = (
      name: place.name,
      address: place.address,
      location: location,
    );
    final openMap = ref.read(mapOpenerProvider);
    Future<void> pickLocation() async {
      final result = await pickLocationOnMap(
        context,
        name: place.name,
        initial: location,
      );
      if (result == null) return;
      await ref
          .read(appControllerProvider.notifier)
          .updatePlace(
            place.copyWith(
              location: result.location,
              clearLocation: result.location == null,
            ),
          );
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (onOpenPlace != null)
            ListTile(
              key: Key('placeCard.${place.id}'),
              title: Text(
                place.name,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: onOpenPlace,
            ),
          if (location != null)
            SizedBox(
              height: 180,
              child: ref.watch(mapViewBuilderProvider)(
                MapViewConfig(
                  pins: [
                    MapPin(id: place.id, title: place.name, location: location),
                  ],
                  interactive: false,
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Text(
                l.placeNoLocation,
                key: const Key('place.noLocation'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          if (place.address.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Text(place.address, style: theme.textTheme.bodyLarge),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
            child: Wrap(
              spacing: 4,
              children: [
                if (onOpenPlace == null)
                  TextButton.icon(
                    key: const Key('place.pickLocation'),
                    icon: const Icon(Icons.push_pin_outlined),
                    label: Text(
                      location == null
                          ? l.placeSetLocation
                          : l.placeChangeLocation,
                    ),
                    onPressed: pickLocation,
                  ),
                TextButton.icon(
                  key: Key(
                    '${onOpenPlace == null ? 'place' : 'placeCard.${place.id}'}.openMap',
                  ),
                  icon: const Icon(Icons.map_outlined),
                  label: Text(l.placeOpenMap),
                  onPressed: () => openMap(target),
                ),
                if (canRoute(target))
                  TextButton.icon(
                    key: Key(
                      '${onOpenPlace == null ? 'place' : 'placeCard.${place.id}'}.route',
                    ),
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

/// ここでの思い出の 1 行。写真があれば小さく出し、押すと思い出の詳細を開く。
class _MemoryRow extends StatelessWidget {
  const _MemoryRow({required this.memory, required this.today});

  final Memory memory;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    // カードにのせず、地の上に区切りの線で並べる。写真は小さく (角の丸みは切符と同じ)
    return ListTile(
      key: Key('place.memory.${memory.id}'),
      contentPadding: EdgeInsets.zero,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        child: SizedBox.square(
          dimension: 48,
          child: memory.photos.isNotEmpty
              ? MemoryPhoto(memory.photos.first)
              : DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    border: Border.all(color: scheme.outlineVariant),
                    borderRadius: BorderRadius.circular(AppTheme.radius),
                  ),
                  child: Icon(
                    Icons.photo_album_outlined,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
        ),
      ),
      title: Text(memory.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(formatDateNear(l, memory.date, today)),
      trailing: Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MemoryDetailScreen(memoryId: memory.id),
        ),
      ),
    );
  }
}
