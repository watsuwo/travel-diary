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

  void _clear() => setState(() {
    _search.clear();
    _filter = PlaceFilter.empty;
  });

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
    List<Place> pick(PlaceFilter f, {required bool visitedSide}) => [
      for (final p in data.places)
        if (visited(p) == visitedSide && f.matches(p)) p,
    ];
    final todo = sortPlaces(
      pick(filter, visitedSide: false),
      sort,
      station: station,
    );
    final done = sortPlaces(
      pick(filter, visitedSide: true),
      sort,
      station: station,
    );
    final selected = _showVisited ? done : todo;
    // シートで選んでいる途中の件数 (いま見ている側で数える)
    int countWith(PlaceFilter f) => pick(f, visitedSide: _showVisited).length;

    final partner = [
      for (final uid in data.pair?.members ?? const <String>[])
        if (uid != data.uid) uid,
    ].firstOrNull;
    String whoName(String uid) =>
        uid == data.uid ? l.addedByMe : data.pair?.names[uid] ?? '';
    String areaName(AreaChoice a) =>
        a.prefecture == null ? l.areaNone : a.city ?? a.prefecture!;
    final tagNames = [
      for (final t in PlaceTag.values)
        if (_filter.tags.contains(t)) placeTagLabel(l, t),
    ];
    final areaNames = [for (final a in _filter.areas) areaName(a)];
    final whoNames = [for (final u in _filter.addedBy) whoName(u)];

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

    Future<void> chooseTags() async {
      final picked = await showMultiChoiceSheet<PlaceTag>(
        context,
        title: l.filterTag,
        selected: _filter.tags,
        options: [
          for (final t in PlaceTag.values)
            SheetOption(value: t, label: placeTagLabel(l, t)),
        ],
        countFor: (v) => countWith(filter.copyWith(tags: v)),
      );
      if (picked != null) {
        setState(() => _filter = _filter.copyWith(tags: picked));
      }
    }

    Future<void> chooseAreas() async {
      // 地域の札には、いま見ている側 (行っていない・行った) の場所がある地域だけを出す
      final (:groups, :noArea) = areaGroups([
        for (final p in data.places)
          if (visited(p) == _showVisited) p,
      ]);
      final picked = await showMultiChoiceSheet<AreaChoice>(
        context,
        title: l.filterArea,
        selected: _filter.areas,
        options: [
          for (final g in groups) ...[
            SheetOption(
              value: AreaChoice(prefecture: g.prefecture),
              label: l.areaWholePrefecture(g.prefecture),
              count: g.count,
            ),
            for (final c in g.cities)
              SheetOption(
                value: AreaChoice(prefecture: g.prefecture, city: c.city),
                label: c.city,
                count: c.count,
                parent: AreaChoice(prefecture: g.prefecture),
              ),
          ],
          if (noArea > 0)
            SheetOption(
              value: AreaChoice.none,
              label: l.areaNone,
              count: noArea,
            ),
        ],
        countFor: (v) => countWith(filter.copyWith(areas: v)),
      );
      if (picked != null) {
        setState(() => _filter = _filter.copyWith(areas: picked));
      }
    }

    Future<void> chooseWho() async {
      final picked = await showMultiChoiceSheet<String>(
        context,
        title: l.filterAddedBy,
        selected: _filter.addedBy,
        options: [
          for (final uid in [data.uid, ?partner])
            SheetOption(value: uid, label: whoName(uid)),
        ],
        countFor: (v) => countWith(filter.copyWith(addedBy: v)),
      );
      if (picked != null) {
        setState(() => _filter = _filter.copyWith(addedBy: picked));
      }
    }

    // 札は短く (札の列が長くなり、地域などの札が画面の外に押し出されないように)。長い名前はシートで出す
    final sortLabel = switch (sort) {
      PlaceSort.newest => l.placeSortChipNewest,
      PlaceSort.oldest => l.placeSortChipOldest,
      PlaceSort.nearStation => l.placeSortChipNearStation,
    };
    return Scaffold(
      body: Column(
        children: [
          // 行っていない・行ったの切り替え (数は、探す・絞り込んだ中の数)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SegmentedButton<bool>(
              key: const Key('places.visitedFilter'),
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(
                    l.placesFilterTodo(todo.length),
                    key: const Key('places.filter.todo'),
                  ),
                ),
                ButtonSegment(
                  value: true,
                  label: Text(
                    l.placesFilterVisited(done.length),
                    key: const Key('places.filter.visited'),
                  ),
                ),
              ],
              selected: {_showVisited},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => _showVisited = v.first),
            ),
          ),
          if (data.places.isNotEmpty) ...[
            ListSearchField(
              controller: _search,
              hint: l.placesSearchHint,
              onChanged: (_) => setState(() {}),
            ),
            // 並べ替えと絞り込みの札 (横に流せる 1 列) と、一覧・地図の切り替え
            Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(left: 16),
                    child: Row(
                      children: [
                        FilterSheetChip(
                          key: const Key('places.sort'),
                          icon: Icons.swap_vert,
                          label: sortLabel,
                          active: false,
                          semanticLabel: '${l.listSortTitle}、$sortLabel',
                          onPressed: chooseSort,
                        ),
                        FilterSheetChip(
                          key: const Key('places.tags'),
                          label: tagNames.isEmpty
                              ? l.filterTag
                              : chipValue(context, tagNames),
                          active: tagNames.isNotEmpty,
                          semanticLabel: [
                            l.filterTag,
                            if (tagNames.isNotEmpty)
                              chipValue(context, tagNames),
                          ].join('、'),
                          onPressed: chooseTags,
                        ),
                        FilterSheetChip(
                          key: const Key('places.areas'),
                          label: areaNames.isEmpty
                              ? l.filterArea
                              : chipValue(context, areaNames),
                          active: areaNames.isNotEmpty,
                          semanticLabel: [
                            l.filterArea,
                            if (areaNames.isNotEmpty)
                              chipValue(context, areaNames),
                          ].join('、'),
                          onPressed: chooseAreas,
                        ),
                        // 相手が加わる前は、保存した人は自分だけなので出さない
                        if (partner != null)
                          FilterSheetChip(
                            key: const Key('places.addedBy'),
                            label: whoNames.isEmpty
                                ? l.filterAddedBy
                                : chipValue(context, whoNames),
                            active: whoNames.isNotEmpty,
                            semanticLabel: [
                              l.filterAddedBy,
                              if (whoNames.isNotEmpty)
                                chipValue(context, whoNames),
                            ].join('、'),
                            onPressed: chooseWho,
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
            if (filter.isActive)
              FilterSummary(
                conditions: [
                  if (_search.text.trim().isNotEmpty)
                    '「${_search.text.trim()}」',
                  ...tagNames,
                  ...areaNames,
                  ...whoNames,
                ],
                count: selected.length,
                onClear: _clear,
              ),
          ],
          Expanded(
            child: data.places.isEmpty
                ? const _Empty()
                : _showMap
                ? _PlacesMap(places: selected, onOpen: _openDetail)
                : selected.isEmpty
                ? filter.isActive
                      ? NoMatch(message: l.placesNoMatch, onClear: _clear)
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
    return ListTile(
      title: Text(place.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          placeTagLabel(l, place.tag),
          if (planned != null)
            l.placeStatusPlanned(formatDate(l, planned.date))
          else if (visited != null)
            l.placeStatusVisited(formatDateNear(l, visited, today)),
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
  const _PlacesMap({required this.places, required this.onOpen});

  final List<Place> places;
  final void Function(String placeId) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
