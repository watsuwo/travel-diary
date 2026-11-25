import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../state/app_controller.dart';
import 'confirm.dart';
import 'date_pick_screen.dart';
import 'l10n.dart';
import 'save_place_sheet.dart';

/// 05 場所詳細。メモ・地図へのリンク。「この日行く」で予定にする。
class PlaceDetailScreen extends ConsumerWidget {
  const PlaceDetailScreen({super.key, required this.placeId});

  final String placeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final place = data.places.where((p) => p.id == placeId).firstOrNull;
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
    final mapQuery = place.address.isNotEmpty
        ? '${place.name} ${place.address}'
        : place.name;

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
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Chip(label: Text(placeTagLabel(l, place.tag))),
              const Spacer(),
              IconButton.filledTonal(
                icon: Icon(hearted ? Icons.favorite : Icons.favorite_border),
                color: hearted ? Theme.of(context).colorScheme.primary : null,
                onPressed: () => ref
                    .read(appControllerProvider.notifier)
                    .toggleHeart(place.id),
              ),
            ],
          ),
          if (heartNames.isNotEmpty)
            Text(l.placeWantedBy(heartNames.join(l.listSeparator))),
          if (place.isMatchedIn(pair))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(l.placeBothWant),
            ),
          const SizedBox(height: 16),
          if (place.memo.isNotEmpty) ...[
            Text(
              l.placeMemoHeading,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            Text(place.memo),
            const SizedBox(height: 16),
          ],
          if (place.address.isNotEmpty) ...[
            Text(
              l.placeAddressHeading,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            Text(place.address),
            const SizedBox(height: 16),
          ],
          Wrap(
            spacing: 8,
            children: [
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
              if (Uri.tryParse(place.url)?.hasScheme ?? false)
                OutlinedButton.icon(
                  icon: const Icon(Icons.open_in_new),
                  label: Text(l.placeOpenSource),
                  onPressed: () => launchUrl(
                    Uri.parse(place.url),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton.icon(
            key: const Key('place.schedule'),
            icon: const Icon(Icons.event_available),
            label: Text(l.placeSchedule),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DatePickScreen(place: place),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
