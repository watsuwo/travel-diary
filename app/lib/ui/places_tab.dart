import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/planning.dart';
import '../state/app_controller.dart';
import 'l10n.dart';
import 'place_detail_screen.dart';

/// 04 行きたい。マッチした場所を上に固定し、タグで絞り込める。
class PlacesTab extends ConsumerStatefulWidget {
  const PlacesTab({super.key});

  @override
  ConsumerState<PlacesTab> createState() => _PlacesTabState();
}

class _PlacesTabState extends ConsumerState<PlacesTab> {
  PlaceTag? _tag;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appControllerProvider).requireValue;
    final places = rankPlaces(
      data.places.where((p) => _tag == null || p.tag == _tag),
      data.pair,
    );
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.placesTitle)),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final t in [null, ...PlaceTag.values])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        t == null ? l.placeTagAll : placeTagLabel(l, t),
                      ),
                      selected: _tag == t,
                      onSelected: (_) => setState(() => _tag = t),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: places.isEmpty
                ? const _Empty()
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 88),
                    itemCount: places.length,
                    itemBuilder: (context, i) => PlaceTile(place: places[i]),
                  ),
          ),
        ],
      ),
    );
  }
}

class PlaceTile extends ConsumerWidget {
  const PlaceTile({super.key, required this.place});

  final Place place;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final hearted = place.hearts.contains(data.uid);
    final matched = data.pair != null && place.isMatchedIn(data.pair!);
    final l = context.l10n;
    return ListTile(
      title: Text(place.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          placeTagLabel(l, place.tag),
          if (matched) l.placesBothWant,
          if (place.memo.isNotEmpty) place.memo,
        ].join(l.listSeparator),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      leading: CircleAvatar(
        backgroundColor: matched
            ? Theme.of(context).colorScheme.primary
            : Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Icon(switch (place.tag) {
          PlaceTag.food => Icons.restaurant,
          PlaceTag.trip => Icons.luggage,
          PlaceTag.outing => Icons.park,
        }, color: matched ? Theme.of(context).colorScheme.onPrimary : null),
      ),
      trailing: IconButton(
        tooltip: hearted ? l.placesUnheartTooltip : l.placesHeartTooltip,
        icon: Icon(
          hearted ? Icons.favorite : Icons.favorite_border,
          color: hearted ? Theme.of(context).colorScheme.primary : null,
        ),
        onPressed: () =>
            ref.read(appControllerProvider.notifier).toggleHeart(place.id),
      ),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PlaceDetailScreen(placeId: place.id),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(context.l10n.placesEmpty, textAlign: TextAlign.center),
      ),
    );
  }
}
