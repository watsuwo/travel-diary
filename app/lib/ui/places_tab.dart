import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/planning.dart';
import '../state/app_controller.dart';
import 'format.dart';
import 'how_to_screen.dart';
import 'l10n.dart';
import 'map_view.dart';
import 'place_detail_screen.dart';

/// 04 行きたい。マッチした場所を上に固定し、タグで絞り込める。
/// 右上で地図に切り替えられる (位置がわかる場所だけピンを立てる)。
class PlacesTab extends ConsumerStatefulWidget {
  const PlacesTab({super.key});

  @override
  ConsumerState<PlacesTab> createState() => _PlacesTabState();
}

class _PlacesTabState extends ConsumerState<PlacesTab> {
  PlaceTag? _tag;
  var _showMap = false;

  /// 「行った」の方を見ているか (はじめは、まだ行っていない場所)。
  var _showVisited = false;

  void _openDetail(String placeId) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PlaceDetailScreen(placeId: placeId),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appControllerProvider).requireValue;
    final today = ref.watch(clockProvider)();
    final shown = [
      for (final p in data.places)
        if (_tag == null || p.tag == _tag) p,
    ];
    // 行った場所 (思い出があり、これからの予定がない) は、まだ行っていない場所と分ける
    bool visited(Place p) =>
        upcomingPlanAt(data.plans, p.id, today) == null &&
        lastVisitAt(data.memories, p.id) != null;
    final places = rankPlaces(shown.where((p) => !visited(p)), data.pair);
    final visitedPlaces = rankPlaces(shown.where(visited), data.pair);
    final selected = _showVisited ? visitedPlaces : places;
    final l = context.l10n;
    return Scaffold(
      body: Column(
        children: [
          // 行っていない・行ったの切り替え (数は、タグで絞り込んだ中の数)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SegmentedButton<bool>(
              key: const Key('places.visitedFilter'),
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(
                    l.placesFilterTodo(places.length),
                    key: const Key('places.filter.todo'),
                  ),
                ),
                ButtonSegment(
                  value: true,
                  label: Text(
                    l.placesFilterVisited(visitedPlaces.length),
                    key: const Key('places.filter.visited'),
                  ),
                ),
              ],
              selected: {_showVisited},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => _showVisited = v.first),
            ),
          ),
          // タグの絞り込みと、一覧・地図の切り替えを 1 行に並べる (上の見出しは置かない)
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(left: 16),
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
              ),
              IconButton(
                key: const Key('places.viewToggle'),
                tooltip: _showMap ? l.placesShowList : l.placesShowMap,
                icon: Icon(_showMap ? Icons.list : Icons.map_outlined),
                onPressed: () => setState(() => _showMap = !_showMap),
              ),
            ],
          ),
          Expanded(
            child: _showMap
                ? _PlacesMap(places: selected, onOpen: _openDetail)
                : selected.isEmpty
                ? (data.places.isEmpty || (_tag != null && shown.isEmpty))
                      ? _Empty(
                          tag: data.places.isEmpty ? null : _tag,
                          onShowAll: () => setState(() => _tag = null),
                        )
                      : Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Text(
                              _showVisited
                                  ? l.placesNoVisited
                                  : l.placesOnlyVisited,
                              key: const Key('places.filterEmpty'),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                // 1 つずつ白いカードにのせて、生成りの地から浮かせる
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                    itemCount: selected.length,
                    itemBuilder: (context, i) =>
                        Card(child: PlaceTile(place: selected[i])),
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
    // 予定が入っている・行ったことがある場所は、それが分かるようにする (タグのすぐあと。切れないように)
    final today = ref.watch(clockProvider)();
    final planned = upcomingPlanAt(data.plans, place.id, today);
    final visited = planned == null
        ? lastVisitAt(data.memories, place.id)
        : null;
    return ListTile(
      title: Text(place.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          placeTagLabel(l, place.tag),
          if (planned != null)
            l.placeStatusPlanned(formatDate(l, planned.date))
          else if (visited != null)
            l.placeStatusVisited(formatDateNear(l, visited, today)),
          if (matched) l.placesBothWant,
          if (place.memo.isNotEmpty) place.memo,
        ].join(l.listSeparator),
        // 予定の日まで読めるよう、2 行まで出す
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      leading: CircleAvatar(
        backgroundColor: matched
            ? Theme.of(context).colorScheme.primary
            : Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Icon(
          placeTagIcon(place.tag),
          // 色を必ず指定する (指定しないと onPrimaryContainer になり、ライトでは白で見えない)
          color: matched
              ? Theme.of(context).colorScheme.onPrimary
              : Theme.of(context).colorScheme.primary,
        ),
      ),
      // 選んでいるか (ハートしたか) も読み上げる
      trailing: IconButton(
        tooltip: hearted ? l.placesUnheartTooltip : l.placesHeartTooltip,
        isSelected: hearted,
        icon: const Icon(Icons.favorite_border),
        selectedIcon: Icon(
          Icons.favorite,
          color: Theme.of(context).colorScheme.primary,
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

/// 行きたい場所の地図。位置がわからない場所の数は上に出す (詳細の画面で地図に置ける)。
class _PlacesMap extends ConsumerWidget {
  const _PlacesMap({required this.places, required this.onOpen});

  final List<Place> places;
  final void Function(String placeId) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pair = ref.watch(appControllerProvider).requireValue.pair;
    final placed = [
      for (final p in places)
        if (p.location != null) p,
    ];
    final unplaced = places.length - placed.length;
    return Column(
      children: [
        if (unplaced > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(
              context.l10n.placesMapUnplaced(unplaced),
              key: const Key('places.mapUnplaced'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        Expanded(
          child: ref.watch(mapViewBuilderProvider)(
            MapViewConfig(
              pins: [
                for (final p in placed)
                  MapPin(
                    id: p.id,
                    title: p.name,
                    location: p.location!,
                    highlighted: pair != null && p.isMatchedIn(pair),
                  ),
              ],
              onPinTap: onOpen,
            ),
          ),
        ),
      ],
    );
  }
}

/// 行きたい場所がないとき。はじめてなのか、タグで絞り込んだからなのかで、書くことを変える。
class _Empty extends StatelessWidget {
  const _Empty({required this.tag, required this.onShowAll});

  /// 絞り込んでいるタグ。場所が 1 つもない (はじめて) なら null。
  final PlaceTag? tag;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final tag = this.tag;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: tag == null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l.placesEmpty, textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  TextButton(
                    key: const Key('places.howToShare'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const HowToScreen(),
                      ),
                    ),
                    child: Text(l.placesHowToShare),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l.placesEmptyTag(placeTagLabel(l, tag)),
                    key: const Key('places.emptyTag'),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    key: const Key('places.showAll'),
                    onPressed: onShowAll,
                    child: Text(l.placesShowAll),
                  ),
                ],
              ),
      ),
    );
  }
}
