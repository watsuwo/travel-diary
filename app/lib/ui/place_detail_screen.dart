import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/place_preview.dart';
import '../domain/planning.dart';
import '../state/app_controller.dart';
import 'confirm.dart';
import 'date_pick_screen.dart';
import 'format.dart';
import 'home_shell.dart';
import 'l10n.dart';
import 'section_heading.dart';
import 'map_pick_screen.dart';
import 'map_view.dart';
import 'save_place_sheet.dart';

/// 05 場所詳細。メモ・地図 (位置がわかれば小さな地図、なければ地図で位置を決める)。「この日行く」で予定にする。
/// これからの予定があれば「◯日に行く予定」と出し、下のボタンを「予定を見る」にする (同じ場所に予定を重ねないように)。
/// 思い出があれば「◯日に行った」と出す。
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
    final hearted = place.hearts.contains(data.uid);
    final heartNames = [
      for (final uid in place.hearts) pair.names[uid] ?? l.placePartnerFallback,
    ];
    // 位置がわかれば、その位置で Google マップを開く
    final location = place.location;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final matched = place.isMatchedIn(pair);
    final today = ref.watch(clockProvider)();
    final planned = upcomingPlanAt(data.plans, place.id, today);
    final visited = lastVisitAt(data.memories, place.id);
    void schedule() => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => DatePickScreen(place: place)),
    );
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

    return Scaffold(
      appBar: AppBar(
        title: Text(place.name),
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
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          // タグと、だれが行きたいか。ハートはここで押す
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: matched
                        ? scheme.primary
                        : scheme.secondaryContainer,
                    child: Icon(
                      placeTagIcon(place.tag),
                      color: matched ? scheme.onPrimary : scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          placeTagLabel(l, place.tag),
                          style: theme.textTheme.titleMedium,
                        ),
                        if (heartNames.isNotEmpty)
                          Text(
                            l.placeWantedBy(heartNames.join(l.listSeparator)),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        if (matched)
                          Text(
                            l.placeBothWant,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        if (planned != null)
                          Text(
                            l.placeStatusPlanned(formatDate(l, planned.date)),
                            key: const Key('place.planned'),
                            style: theme.textTheme.bodyMedium,
                          ),
                        if (visited != null)
                          Text(
                            l.placeStatusVisited(
                              formatDateNear(l, visited, today),
                            ),
                            key: const Key('place.visited'),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    iconSize: 28,
                    icon: Icon(
                      hearted ? Icons.favorite : Icons.favorite_border,
                    ),
                    color: scheme.primary,
                    onPressed: () => ref
                        .read(appControllerProvider.notifier)
                        .toggleHeart(place.id),
                  ),
                ],
              ),
            ),
          ),
          if (place.memo.isNotEmpty) ...[
            SectionHeading(l.placeMemoHeading),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(place.memo, style: theme.textTheme.bodyLarge),
              ),
            ),
          ],
          if (place.address.isNotEmpty || location != null)
            SectionHeading(l.placeAddressHeading),
          if (place.address.isNotEmpty || location != null)
            Card(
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
                            MapPin(
                              id: place.id,
                              title: place.name,
                              location: location,
                            ),
                          ],
                          interactive: false,
                        ),
                      ),
                    ),
                  if (place.address.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                      child: Text(
                        place.address,
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                key: const Key('place.pickLocation'),
                icon: const Icon(Icons.push_pin_outlined),
                label: Text(
                  location == null ? l.placeSetLocation : l.placeChangeLocation,
                ),
                onPressed: pickLocation,
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.map_outlined),
                label: Text(l.placeOpenMap),
                onPressed: () => launchUrl(
                  Uri.https('www.google.com', '/maps/search/', {
                    'api': '1',
                    'query': mapQuery,
                  }),
                  mode: LaunchMode.externalApplication,
                ),
              ),
              // http・https の URL だけを開く (相手が書いた値なので、ほかのアプリを動かす URL は開かない)
              if (webUrl(place.url) case final source?)
                OutlinedButton.icon(
                  icon: const Icon(Icons.open_in_new),
                  label: Text(l.placeOpenSource),
                  onPressed: () =>
                      launchUrl(source, mode: LaunchMode.externalApplication),
                ),
            ],
          ),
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
                  onPressed: schedule,
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 予定があれば、その日をカレンダーで開く
                    FilledButton.icon(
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
                    TextButton(
                      key: const Key('place.schedule'),
                      onPressed: schedule,
                      child: Text(l.placeScheduleAnother),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
