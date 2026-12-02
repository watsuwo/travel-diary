import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/hint_store.dart';
import '../data/list_settings_store.dart';
import '../domain/list_filters.dart';
import '../domain/models.dart';
import '../domain/planning.dart';
import '../state/app_controller.dart';
import '../state/weekend_controller.dart';
import 'empty_guide.dart';
import 'format.dart';
import 'home_tab.dart' show skippedPlanIds;
import 'how_to_screen.dart';
import 'l10n.dart';
import 'list_filter_widgets.dart';
import 'map_view.dart';
import 'place_detail_screen.dart';
import 'place_filter_sheet.dart';
import 'save_place_sheet.dart';

/// 04 行きたい。行きたい・行った・すべてを切り替え、名前・地域で探し、タグ・地域・保存した人で絞り込み、並べ替える
/// (docs/DESIGN.md「04 行きたい: 探す・絞り込む・並べ替える」)。
/// 右上で地図に切り替えられる (位置がわかる場所だけピンを立てる。一覧と同じ条件をかける)。
class PlacesTab extends ConsumerStatefulWidget {
  const PlacesTab({super.key});

  @override
  ConsumerState<PlacesTab> createState() => _PlacesTabState();
}

/// 見ている場所の範囲 (はじめは、まだ行っていない「行きたい」)。
enum _Status { todo, visited, all }

class _PlacesTabState extends ConsumerState<PlacesTab> {
  final _search = TextEditingController();

  /// 検索の文字のほかの条件 (タグ・地域・保存した人)。開き直すと外れる。
  var _filter = PlaceFilter.empty;
  late var _sort = ref.read(listSettingsStoreProvider).placeSort;
  var _showMap = false;

  /// 見ている範囲。文字を入れていないときの選び。
  var _status = _Status.todo;

  /// 文字を入れているあいだの範囲 (入れ始めは「すべて」。文字を消すと忘れる)。
  _Status? _searchStatus;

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
    // 文字を入れたら、まず全体から探す。そこから「行きたい」「行った」に絞れる
    final status = searching ? (_searchStatus ?? _Status.all) : _status;
    final onScreen = filter.matcher(context);
    final matching = data.places.where(onScreen).toList();
    final doneCount = matching.where((p) => visitedIds.contains(p.id)).length;
    final scope = [
      for (final p in data.places)
        if (switch (status) {
          _Status.all => true,
          _Status.visited => visitedIds.contains(p.id),
          _Status.todo => !visitedIds.contains(p.id),
        })
          p,
    ];
    final selected = sortPlaces(scope.where(onScreen), sort, station: station);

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

    final sortLabel = switch (sort) {
      PlaceSort.newest => l.placeSortChipNewest,
      PlaceSort.oldest => l.placeSortChipOldest,
      PlaceSort.nearStation => l.placeSortChipNearStation,
    };
    final activeChips = [
      for (final t in _filter.tags)
        (
          label: placeTagLabel(l, t),
          remove: () =>
              _filter = _filter.copyWith(tags: {..._filter.tags}..remove(t)),
        ),
      if (_filter.untagged)
        (
          label: l.filterTagNone,
          remove: () => _filter = _filter.copyWith(untagged: false),
        ),
      for (final a in _filter.areas)
        (
          label: a.city ?? a.prefecture ?? l.areaNone,
          remove: () =>
              _filter = _filter.copyWith(areas: {..._filter.areas}..remove(a)),
        ),
      for (final uid in _filter.addedBy)
        (
          label: people[uid] ?? l.filterAddedBy,
          remove: () => _filter = _filter.copyWith(
            addedBy: {..._filter.addedBy}..remove(uid),
          ),
        ),
    ];
    final activeCount = activeChips.length;

    return Scaffold(
      body: Column(
        children: [
          if (data.places.isNotEmpty) ...[
            ListSearchField(
              controller: _search,
              hint: l.placesSearchHint,
              onChanged: (_) => setState(() {
                if (_search.text.trim().isEmpty) _searchStatus = null;
              }),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton.icon(
                    key: const Key('places.filters'),
                    icon: Badge(
                      isLabelVisible: activeCount > 0,
                      label: Text('$activeCount'),
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      textColor: Theme.of(context).colorScheme.onPrimary,
                      offset: const Offset(8, -6),
                      child: const Icon(Icons.tune, size: 20),
                    ),
                    label: Text(l.browseCommonFilter),
                    onPressed: chooseFilters,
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
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: ListTabs<_Status>(
                      key: const Key('places.visitedFilter'),
                      selected: status,
                      onChanged: (v) => setState(() {
                        if (searching) {
                          _searchStatus = v;
                        } else {
                          _status = v;
                        }
                      }),
                      items: [
                        (
                          value: _Status.todo,
                          label: l.placesStatusTodo,
                          count: matching.length - doneCount,
                          key: const Key('places.filter.todo'),
                        ),
                        (
                          value: _Status.visited,
                          label: l.placesStatusVisited,
                          count: doneCount,
                          key: const Key('places.filter.visited'),
                        ),
                        (
                          value: _Status.all,
                          label: l.placesStatusAll,
                          count: matching.length,
                          key: const Key('places.filter.all'),
                        ),
                      ],
                    ),
                  ),
                  if (!_showMap) ...[
                    const SizedBox(width: 8),
                    SortChip(
                      key: const Key('places.sort'),
                      label: sortLabel,
                      tooltip: '${l.listSortTitle}${l.listSeparator}$sortLabel',
                      onPressed: chooseSort,
                    ),
                  ],
                ],
              ),
            ),
            if (activeChips.isNotEmpty)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: Row(
                    spacing: 6,
                    children: [
                      for (final chip in activeChips)
                        InputChip(
                          label: Text(chip.label),
                          deleteButtonTooltipMessage: l.filterChipRemove(
                            chip.label,
                          ),
                          visualDensity: VisualDensity.compact,
                          onDeleted: () => setState(chip.remove),
                        ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 4),
          ],
          Expanded(
            child: data.places.isEmpty
                ? _Empty(canAdd: data.pair?.isUnpaired == false)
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
                              _searchStatus = null;
                            }
                          }),
                        )
                      : Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Text(
                              status == _Status.visited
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
                      status,
                      sort,
                      _search.text,
                      _filter.tags,
                      _filter.untagged,
                      _filter.areas,
                      _filter.addedBy,
                    )),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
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
    final theme = Theme.of(context);
    // 予定か行った日・だれが保存したかは、地域とタグの行から分けて出す (途中で折れて読みにくくならないように)
    final status = planned != null
        ? l.placeStatusPlanned(formatDate(l, planned.date))
        : visited != null
        ? l.placeStatusVisited(formatDateNear(l, visited, today))
        : null;
    // 地域・タグがなければ、その行は出さない (空の行が残ると、名前が上に寄って、アイコンの高さの真ん中に来ない)
    final detail = [
      if (place.area case final area?) area.label,
      if (place.tag != null) placeTagLabel(l, place.tag!),
    ].join(l.listSeparator);
    final lines = [
      if (detail.isNotEmpty)
        Text(detail, maxLines: 1, overflow: TextOverflow.ellipsis),
      if (status != null)
        Text(
          status,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
      if (byPartner != null)
        Text(
          l.placeSavedBy(byPartner),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
    ];
    return ListTile(
      title: Text(place.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      // 補足が 1 行もなければ、名前だけの 1 行にする (アイコンと上下の真ん中にそろう)
      subtitle: lines.isEmpty
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: lines,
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

/// 行きたい場所が 1 つもないとき (はじめて)。説明の直下に「場所を保存」を置き、保存のしかたへも案内する。
/// ペアを解除したあとは新しく足せないので、「場所を保存」は出さない。
class _Empty extends StatelessWidget {
  const _Empty({required this.canAdd});

  final bool canAdd;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return EmptyGuide(
      key: const Key('places.empty'),
      icon: Icons.bookmark_add_outlined,
      title: l.placesEmptyTitle,
      body: l.placesEmptyBody,
      action: canAdd
          ? FilledButton.icon(
              key: const Key('places.empty.save'),
              icon: const Icon(Icons.add),
              label: Text(l.placesEmptySave),
              onPressed: () => showSavePlaceSheet(context),
            )
          : null,
      secondary: TextButton(
        key: const Key('places.howToShare'),
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => const HowToScreen())),
        child: Text(l.placesHowToShare),
      ),
    );
  }
}
