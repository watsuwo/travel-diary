import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/hint_store.dart';
import '../domain/models.dart';
import '../domain/place_preview.dart';
import '../domain/planning.dart';
import '../state/app_controller.dart';
import 'confirm.dart';
import 'date_pick_screen.dart';
import 'format.dart';
import 'home_shell.dart';
import 'home_tab.dart' show skippedPlanIds;
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'map_pick_screen.dart';
import 'map_view.dart';
import 'memory_detail_screen.dart';
import 'memory_photo.dart';
import 'save_place_sheet.dart';
import 'section_heading.dart';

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
        appBar: AppBar(),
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
    final skipped = skippedPlanIds(ref.watch(dismissedHintsProvider));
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
    // ここでの思い出 (新しい順)。いちばん新しい写真を上に大きく出す
    final memories = [
      for (final m in data.memories)
        if (m.placeIds.contains(place.id)) m,
    ]..sort((a, b) => b.date.compareTo(a.date));
    final photo = memories
        .expand((m) => m.photos.isEmpty ? const <String>[] : [m.photos.first])
        .firstOrNull;
    final source = webUrl(place.url);

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: l.commonEditTooltip,
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => showSavePlaceSheet(context, editing: place),
          ),
          IconButton(
            tooltip: l.commonDeleteTooltip,
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              if (!await confirmDelete(
                context,
                l.placeDeleteConfirm(place.name),
              )) {
                return;
              }
              await ref
                  .read(appControllerProvider.notifier)
                  .deletePlace(place.id);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          if (photo != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: AspectRatio(
                  key: const Key('place.photo'),
                  aspectRatio: 16 / 10,
                  child: MemoryPhoto(photo),
                ),
              ),
            ),
          // 名前とタグ、だれがいつ保存したか
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: scheme.secondaryContainer,
                child: Icon(placeTagIcon(place.tag), color: scheme.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place.name,
                      key: const Key('place.name'),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        placeTagLabel(l, place.tag),
                        l.placeSavedByOn(
                          savedBy,
                          formatDateNear(l, place.createdAt, today),
                        ),
                      ].join(l.listSeparator),
                      key: const Key('place.savedBy'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          // 予定と行った日
          if (planned != null || visited != null) ...[
            const SizedBox(height: 16),
            Card(
              child: Column(
                children: [
                  if (planned != null)
                    ListTile(
                      key: const Key('place.planned'),
                      leading: Icon(Icons.event, color: scheme.primary),
                      title: Text(
                        l.placeStatusPlanned(formatDate(l, planned.date)),
                      ),
                      subtitle: planned.startTime == null
                          ? null
                          : Text(planned.startTime!),
                    ),
                  if (visited != null)
                    ListTile(
                      key: const Key('place.visited'),
                      leading: Icon(
                        Icons.check_circle_outline,
                        color: scheme.tertiary,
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
            ),
          ],
          // 場所: 地図と住所。位置がなければ、地図で決めるよう案内する
          SectionHeading(l.placeAddressHeading),
          _LocationCard(place: place),
          // 保存元のページ (http・https の URL だけを開く。相手が書いた値なので、ほかのアプリを動かす URL は開かない)
          if (source != null) ...[
            SectionHeading(l.placeSourceHeading),
            Card(
              child: ListTile(
                key: const Key('place.source'),
                leading: CircleAvatar(
                  backgroundColor: scheme.surfaceContainerHighest,
                  child: Icon(Icons.link, color: scheme.primary),
                ),
                title: Text(source.host.replaceFirst(RegExp(r'^www\.'), '')),
                subtitle: Text(
                  source.toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.open_in_new),
                onTap: () =>
                    launchUrl(source, mode: LaunchMode.externalApplication),
              ),
            ),
          ],
          // ここでの思い出
          if (memories.isNotEmpty) ...[
            SectionHeading(l.placeMemoriesHeading),
            for (final m in memories) _MemoryRow(memory: m, today: today),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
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
              // 予定があれば、その日をカレンダーで開く (同じ場所に予定を重ねない)
              : FilledButton.icon(
                  key: const Key('place.viewPlan'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  icon: const Icon(Icons.event),
                  label: Text(l.placeViewPlan),
                  onPressed: () {
                    Navigator.of(context).popUntil((r) => r.isFirst);
                    ref
                        .read(calendarDayRequestProvider.notifier)
                        .show(planned.date);
                  },
                ),
        ),
      ),
    );
  }
}

/// 場所のカード。位置があれば地図と住所と「地図で見る」「位置を変更」、なければ案内と「地図で位置を決める」。
class _LocationCard extends ConsumerWidget {
  const _LocationCard({required this.place});

  final Place place;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final location = place.location;
    final mapQuery = location != null
        ? '${location.lat},${location.lng}'
        : place.address.isNotEmpty
        ? '${place.name} ${place.address}'
        : place.name;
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

    void openMap() => launchUrl(
      Uri.https('www.google.com', '/maps/search/', {
        'api': '1',
        'query': mapQuery,
      }),
      mode: LaunchMode.externalApplication,
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
                  key: const Key('place.openMap'),
                  icon: const Icon(Icons.map_outlined),
                  label: Text(l.placeOpenMap),
                  onPressed: openMap,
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
    return Card(
      child: ListTile(
        key: Key('place.memory.${memory.id}'),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox.square(
            dimension: 48,
            child: memory.photos.isNotEmpty
                ? MemoryPhoto(memory.photos.first)
                : ColoredBox(
                    color: scheme.secondaryContainer,
                    child: Icon(
                      Icons.photo_album_outlined,
                      color: scheme.primary,
                    ),
                  ),
          ),
        ),
        title: Text(memory.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(formatDateNear(l, memory.date, today)),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => MemoryDetailScreen(memoryId: memory.id),
          ),
        ),
      ),
    );
  }
}
