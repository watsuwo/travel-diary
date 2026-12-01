import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/hint_store.dart';
import '../data/list_settings_store.dart';
import '../domain/list_filters.dart';
import '../domain/models.dart';
import '../domain/planning.dart';
import '../state/app_controller.dart';
import '../state/weekend_controller.dart';
import 'format.dart';
import 'home_tab.dart' show skippedPlanIds;
import 'how_to_screen.dart';
import 'l10n.dart';
import 'list_filter_widgets.dart';
import 'map_view.dart';
import 'place_detail_screen.dart';
import 'place_filter_sheet.dart';

/// 04 行きたい。行っていない・行ったを切り替え、名前・地域で探し、タグ・地域・保存した人で絞り込み、並べ替える
/// (docs/DESIGN.md「04 行きたい: 探す・絞り込む・並べ替える」)。
/// 右上で地図に切り替えられる (位置がわかる場所だけピンを立てる。一覧と同じ条件をかける)。
class PlacesTab extends ConsumerStatefulWidget {
  const PlacesTab({super.key});

  @override
  ConsumerState<PlacesTab> createState() => _PlacesTabState();
}

class _PlacesTabState extends ConsumerState<PlacesTab> {
  final _search = TextEditingController();

  /// 検索の文字のほかの条件 (タグ・地域・保存した人)。開き直すと外れる。
  var _filter = PlaceFilter.empty;
  late var _sort = ref.read(listSettingsStoreProvider).placeSort;
  var _showMap = false;

  /// 「行った」の方を見ているか (はじめは、まだ行っていない場所)。
  var _showVisited = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openDetail(String placeId) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PlaceDetailScreen(placeId: placeId),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appControllerProvider).requireValue;
    final today = ref.watch(clockProvider)();
    final l = context.l10n;
    final weekend = ref.watch(weekendProvider).value?.settings;
    final station = weekend?.stationLocation;
    // 駅を決めていなければ、駅から近い順は選べない (覚えていても新しい順で出す)
    final sort = _sort == PlaceSort.nearStation && station == null
        ? PlaceSort.newest
        : _sort;
    final filter = _filter.copyWith(query: _search.text);
    // 行った場所 (思い出か過ぎた予定があり、これからの予定がない) は、まだ行っていない場所と分ける
    final skipped = skippedPlanIds(ref.watch(dismissedHintsProvider));
    bool visited(Place p) =>
        upcomingPlanAt(data.plans, p.id, today) == null &&
        lastVisitAt(data.plans, data.memories, p.id, today, skipped: skipped) !=
            null;
    final visitedIds = {
      for (final p in data.places)
        if (visited(p)) p.id,
    };
    final searching = _search.text.trim().isNotEmpty;
    final scope = [
      for (final p in data.places)
        if (searching || visitedIds.contains(p.id) == _showVisited) p,
    ];
    final matching = data.places.where(filter.matches).toList();
    final doneCount = matching.where((p) => visitedIds.contains(p.id)).length;
    final selected = sortPlaces(
      scope.where(filter.matches),
      sort,
      station: station,
    );

    final partner = [
      for (final uid in data.pair?.members ?? const <String>[])
        if (uid != data.uid) uid,
    ].firstOrNull;
    final people = {
      data.uid: l.addedByMe,
      ?partner: data.pair?.names[partner] ?? l.filterAddedBy,
    };

    Future<void> chooseFilters() async {
      FocusManager.instance.primaryFocus?.unfocus();
      final next = await showPlaceFilterSheet(
        context,
        places: scope,
        initial: filter,
        people: people,
      );
      if (next != null && mounted) {
        setState(() => _filter = next.copyWith(query: ''));
      }
    }

    Future<void> chooseSort() async {
      final picked = await showSingleChoiceSheet<PlaceSort>(
        context,
        title: l.listSortTitle,
        selected: sort,
        options: [
          (value: PlaceSort.newest, label: l.placeSortNewest),
          (value: PlaceSort.oldest, label: l.placeSortOldest),
          if (weekend != null && station != null)
            (
              value: PlaceSort.nearStation,
              label: l.placeSortNearStation(weekend.stationName),
            ),
        ],
      );
      if (picked == null) return;
      setState(() => _sort = picked);
      await ref.read(listSettingsStoreProvider).setPlaceSort(picked);
    }

    return Scaffold(
      body: Column(
        children: [
          if (data.places.isNotEmpty) ...[
            ListSearchField(
              controller: _search,
              hint: l.placesSearchHint,
              onChanged: (_) => setState(() {}),
              trailing: TextButton.icon(
                key: const Key('places.filters'),
                icon: Icon(
                  _filter.isActive ? Icons.filter_alt : Icons.tune,
                  size: 18,
                ),
                label: Text(l.browseCommonFilter),
                onPressed: chooseFilters,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(
                    child: searching
                        ? Text(
                            '${l.browsePlaceAllStatus}  ${l.browseCommonResultCount(selected.length)}',
                            key: const Key('list.filterSummary'),
                            style: Theme.of(context).textTheme.titleSmall,
                          )
                        : SegmentedButton<bool>(
                            key: const Key('places.visitedFilter'),
                            style: SegmentedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                            ),
                            segments: [
                              ButtonSegment(
                                value: false,
                                label: Text(
                                  l.placesFilterTodo(
                                    matching.length - doneCount,
                                  ),
                                  key: const Key('places.filter.todo'),
                                ),
                              ),
                              ButtonSegment(
                                value: true,
                                label: Text(
                                  l.placesFilterVisited(doneCount),
                                  key: const Key('places.filter.visited'),
                                ),
                              ),
                            ],
                            selected: {_showVisited},
                            showSelectedIcon: false,
                            onSelectionChanged: (v) =>
                                setState(() => _showVisited = v.single),
                          ),
                  ),
                  if (!_showMap)
                    IconButton(
                      key: const Key('places.sort'),
                      tooltip:
                          '${l.listSortTitle}${l.listSeparator}${switch (sort) {
                            PlaceSort.newest => l.placeSortChipNewest,
                            PlaceSort.oldest => l.placeSortChipOldest,
                            PlaceSort.nearStation => l.placeSortChipNearStation,
                          }}',
                      onPressed: chooseSort,
                      icon: const Icon(Icons.sort),
                    ),
                  IconButton(
                    key: const Key('places.viewToggle'),
                    tooltip: _showMap ? l.placesShowList : l.placesShowMap,
                    icon: Icon(_showMap ? Icons.list : Icons.map_outlined),
                    onPressed: () => setState(() => _showMap = !_showMap),
                  ),
                ],
              ),
            ),
            if (_filter.isActive)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  spacing: 6,
                  children: [
                    for (final t in _filter.tags)
                      InputChip(
                        label: Text(placeTagLabel(l, t)),
                        deleteButtonTooltipMessage: l.filterChipRemove(
                          placeTagLabel(l, t),
                        ),
                        onDeleted: () => setState(
                          () => _filter = _filter.copyWith(
                            tags: {..._filter.tags}..remove(t),
                          ),
                        ),
                      ),
                    for (final a in _filter.areas)
                      InputChip(
                        label: Text(a.city ?? a.prefecture ?? l.areaNone),
                        deleteButtonTooltipMessage: l.filterChipRemove(
                          a.city ?? a.prefecture ?? l.areaNone,
                        ),
                        onDeleted: () => setState(
                          () => _filter = _filter.copyWith(
                            areas: {..._filter.areas}..remove(a),
                          ),
                        ),
                      ),
                    for (final uid in _filter.addedBy)
                      InputChip(
                        label: Text(people[uid] ?? l.filterAddedBy),
                        deleteButtonTooltipMessage: l.filterChipRemove(
                          people[uid] ?? l.filterAddedBy,
                        ),
                        onDeleted: () => setState(
                          () => _filter = _filter.copyWith(
                            addedBy: {..._filter.addedBy}..remove(uid),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
          Expanded(
            child: data.places.isEmpty
                ? const _Empty()
                : selected.isEmpty
                ? filter.isActive
                      ? NoMatch(
                          message: l.placesNoMatch,
                          actionLabel: _filter.isActive
                              ? l.filterClear
                              : l.searchClearTooltip,
                          onClear: () => setState(() {
                            if (_filter.isActive) {
                              _filter = PlaceFilter.empty;
                            } else {
                              _search.clear();
                            }
                          }),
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
                : _showMap
                ? _PlacesMap(
                    places: selected,
                    onOpen: _openDetail,
                    onList: () => setState(() => _showMap = false),
                  )
                : ListView.builder(
                    // 条件や並びを変えたら、一覧を先頭から見せる (前の位置のままだと、先頭の場所が上で切れる)
                    key: ValueKey((
                      _showVisited,
                      sort,
                      _search.text,
                      _filter.tags,
                      _filter.areas,
                      _filter.addedBy,
                    )),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    itemCount: selected.length,
                    itemBuilder: (context, i) => Card(
                      child: PlaceTile(
                        place: selected[i],
                        searchResult: searching,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class PlaceTile extends ConsumerWidget {
  const PlaceTile({super.key, required this.place, this.searchResult = false});

  final bool searchResult;

  final Place place;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    // 相手が保存した場所は、だれが保存したかを出す (相手の行きたい場所が分かるように)
    final byPartner = place.addedBy != data.uid
        ? data.pair?.names[place.addedBy]
        : null;
    final l = context.l10n;
    // 予定が入っている・行ったことがある場所は、それが分かるようにする (タグのすぐあと。切れないように)
    final today = ref.watch(clockProvider)();
    final planned = upcomingPlanAt(data.plans, place.id, today);
    final visited = planned == null
        ? lastVisitAt(
            data.plans,
            data.memories,
            place.id,
            today,
            skipped: skippedPlanIds(ref.watch(dismissedHintsProvider)),
          )
        : null;
    return ListTile(
      title: Text(place.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          if (place.area case final area?) area.label,
          placeTagLabel(l, place.tag),
          if (planned != null)
            l.placeStatusPlanned(formatDate(l, planned.date))
          else if (visited != null)
            l.placeStatusVisited(formatDateNear(l, visited, today)),
          if (searchResult && planned == null && visited == null)
            l.browsePlaceUnvisited,
          if (byPartner != null) l.placeSavedBy(byPartner),
        ].join(l.listSeparator),
        // 予定の日まで読めるよう、2 行まで出す
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      leading: CircleAvatar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Icon(
          placeTagIcon(place.tag),
          // 色を必ず指定する (指定しないと onPrimaryContainer になり、ライトでは白で見えない)
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
      trailing: const Icon(Icons.chevron_right),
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
  const _PlacesMap({
    required this.places,
    required this.onOpen,
    required this.onList,
  });

  final VoidCallback onList;

  final List<Place> places;
  final void Function(String placeId) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final placed = [
      for (final p in places)
        if (p.location != null) p,
    ];
    final unplaced = places.length - placed.length;
    if (placed.isEmpty) {
      return NoMatch(
        message: context.l10n.browsePlaceMapMissing(unplaced),
        actionLabel: context.l10n.browseCommonList,
        onClear: onList,
      );
    }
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
                  MapPin(id: p.id, title: p.name, location: p.location!),
              ],
              onPinTap: onOpen,
            ),
          ),
        ),
      ],
    );
  }
}

/// 行きたい場所が 1 つもないとき (はじめて)。保存のしかたへ案内する。
class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l.placesEmpty, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            TextButton(
              key: const Key('places.howToShare'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const HowToScreen()),
              ),
              child: Text(l.placesHowToShare),
            ),
          ],
        ),
      ),
    );
  }
}
