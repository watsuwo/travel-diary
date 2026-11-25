import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/planning.dart';
import '../state/app_controller.dart';
import 'place_detail_screen.dart';
import 'save_place_sheet.dart';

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
    return Scaffold(
      appBar: AppBar(title: const Text('行きたい')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('places.add'),
        heroTag: 'places.add',
        icon: const Icon(Icons.add),
        label: const Text('保存'),
        onPressed: () => showSavePlaceSheet(context),
      ),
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
                      label: Text(t?.label ?? 'すべて'),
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
    return ListTile(
      title: Text(place.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          place.tag.label,
          if (matched) 'ふたりとも行きたい',
          if (place.memo.isNotEmpty) place.memo,
        ].join('・'),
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
        tooltip: hearted ? 'ハートを外す' : '行きたい',
        icon: Icon(
          hearted ? Icons.favorite : Icons.favorite_border,
          color: hearted ? Colors.pink : null,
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
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Text(
          '行きたい場所はまだありません。\nInstagram や Google マップで見つけたお店を「保存」から貯めましょう。',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
