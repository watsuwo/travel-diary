import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/photo_picker.dart';

import 'package:material_ui/material_ui.dart';

import '../data/list_settings_store.dart';
import '../domain/list_filters.dart';
import '../domain/memory_views.dart';
import '../domain/models.dart';
import '../state/app_controller.dart';
import 'empty_guide.dart';
import 'format.dart';
import 'l10n.dart';
import 'list_filter_widgets.dart';
import 'section_heading.dart';
import 'make_memory_screen.dart' show MakeMemoryScreen;
import 'map_view.dart';
import 'memory_detail_screen.dart';
import 'memory_photo.dart';
import 'photo_viewer_screen.dart';
import 'ticket.dart';

/// 09 思い出。タイムライン (月ごとの見出しを付けた新しい順)・アルバム (写真だけ)・地図 (行った場所) を切り替える。
/// 見方は覚えず、開くたびにタイムラインから始める (docs/DESIGN.md の「09 思い出: タイムライン・アルバム・思い出マップ」)。
class MemoriesTab extends ConsumerStatefulWidget {
  const MemoriesTab({super.key});

  @override
  ConsumerState<MemoriesTab> createState() => _MemoriesTabState();
}

enum _View { timeline, album, map }

class _MemoriesTabState extends ConsumerState<MemoriesTab> {
  var _view = _View.timeline;

  /// 絞り込んでいる年。すべてなら null。
  int? _year;

  /// 検索の文字 (題名と行った場所の名前)。開き直すと外れる。
  final _search = TextEditingController();
  late var _sort = ref.read(listSettingsStoreProvider).memorySort;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _chooseSort() async {
    final l = context.l10n;
    final picked = await showSingleChoiceSheet<MemorySort>(
      context,
      title: l.listSortTitle,
      selected: _sort,
      options: [
        (value: MemorySort.newest, label: l.memorySortNewest),
        (value: MemorySort.oldest, label: l.memorySortOldest),
      ],
    );
    if (picked == null || !mounted) return;
    setState(() => _sort = picked);
    await ref.read(listSettingsStoreProvider).setMemorySort(picked);
  }

  Future<void> _chooseYear(List<int> years, int? year) async {
    final l = context.l10n;
    final picked = await showSingleChoiceSheet<String>(
      context,
      title: l.browseMemoryYear,
      selected: year?.toString() ?? '',
      options: [
        (value: '', label: l.browseMemoryAllYears),
        for (final y in years) (value: y.toString(), label: l.memoriesYear(y)),
      ],
    );
    if (picked != null && mounted) setState(() => _year = int.tryParse(picked));
  }

  void _showTimeline() => setState(() => _view = _View.timeline);

  void _openMemory(String memoryId) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => MemoryDetailScreen(memoryId: memoryId),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appControllerProvider).requireValue;
    final l = context.l10n;
    // 思い出のある年 (新しい順)。2 年以上にまたがるときだけ、年で絞り込める
    final years = ({for (final m in data.memories) m.date.year}.toList()
      ..sort((a, b) => b.compareTo(a)));
    // 絞り込んでいた年の思い出がなくなったら (消した・日付を直した)、すべてに戻す
    final year = years.contains(_year) ? _year : null;
    // 年で絞り、検索の文字で絞り、並べ替える (タイムライン・アルバム・地図のどれにも同じものを出す)
    final memories = filterMemories(
      [
        for (final m in data.memories)
          if (year == null || m.date.year == year) m,
      ],
      data.places,
      query: _search.text,
      sort: _sort,
    );
    final searching = _search.text.trim().isNotEmpty;
    final sortLabel = _sort == MemorySort.newest
        ? l.memorySortNewest
        : l.memorySortOldest;
    return Scaffold(
      body: data.memories.isEmpty
          ? EmptyGuide(
              key: const Key('memories.empty'),
              icon: Icons.photo_library_outlined,
              title: l.memoriesEmpty,
              // ペアを解除したあとは新しく足せないので、説明も「思い出を追加」も出さない
              body: data.pair?.isUnpaired == false ? l.memoriesFirstHint : null,
              action: data.pair?.isUnpaired == false
                  ? FilledButton.icon(
                      key: const Key('memories.empty.add'),
                      icon: const Icon(Icons.add),
                      label: Text(l.addMemoryTooltip),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const MakeMemoryScreen(),
                        ),
                      ),
                    )
                  : null,
            )
          : Column(
              children: [
                ListSearchField(
                  controller: _search,
                  hint: l.memoriesSearchHint,
                  onChanged: (_) => setState(() {}),
                  trailing: years.length > 1
                      ? TextButton.icon(
                          key: const Key('memories.years'),
                          onPressed: () => _chooseYear(years, year),
                          icon: const Icon(Icons.date_range_outlined, size: 18),
                          label: Text(
                            year == null
                                ? l.browseMemoryYear
                                : l.memoriesYear(year),
                          ),
                        )
                      : null,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 16, 4),
                  child: TabsWithSort(
                    tabs: _ViewPicker(
                      view: _view,
                      onChanged: (view) => setState(() => _view = view),
                    ),
                    sort: _view == _View.map
                        ? null
                        : SortChip(
                            key: const Key('memories.sort'),
                            label: sortLabel,
                            tooltip:
                                '${l.listSortTitle}${l.listSeparator}$sortLabel',
                            onPressed: _chooseSort,
                          ),
                  ),
                ),
                Expanded(
                  child: switch (_view) {
                    _ when searching && memories.isEmpty => NoMatch(
                      message: l.memoriesNoMatch,
                      actionLabel: year == null
                          ? l.searchClearTooltip
                          : l.browseMemoryShowAllYears,
                      onClear: year == null
                          ? () => setState(_search.clear)
                          : () => setState(() => _year = null),
                    ),
                    _View.timeline => _Timeline(
                      memories: memories,
                      resultCount: searching,
                    ),
                    _View.album => _Album(
                      memories: memories,
                      filtered: searching || year != null,
                      onShowList: _showTimeline,
                    ),
                    _View.map => _MemoryMap(
                      memories: memories,
                      places: data.places,
                      plans: data.plans,
                      onShowList: _showTimeline,
                      onOpen: _openMemory,
                    ),
                  },
                ),
              ],
            ),
    );
  }
}

class _ViewPicker extends StatelessWidget {
  const _ViewPicker({required this.view, required this.onChanged});

  final _View view;
  final ValueChanged<_View> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final labels = {
      _View.timeline: l.memoriesViewTimeline,
      _View.album: l.memoriesViewAlbum,
      _View.map: l.memoriesViewMap,
    };
    return LayoutBuilder(
      builder: (context, constraints) {
        final largeText = MediaQuery.textScalerOf(context).scale(14) > 18;
        if (largeText || constraints.maxWidth < 190) {
          return Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              key: const Key('memories.view'),
              icon: const Icon(Icons.unfold_more),
              label: Text(labels[view]!),
              onPressed: () async {
                final picked = await showSingleChoiceSheet<_View>(
                  context,
                  title: l.browseMemoryViewMode,
                  selected: view,
                  options: [
                    for (final e in labels.entries)
                      (value: e.key, label: e.value),
                  ],
                );
                if (picked != null && context.mounted) onChanged(picked);
              },
            ),
          );
        }
        return ListTabs<_View>(
          key: const Key('memories.view'),
          selected: view,
          onChanged: onChanged,
          items: [
            for (final e in labels.entries)
              (value: e.key, label: e.value, count: null, key: null),
          ],
        );
      },
    );
  }
}

/// タイムライン。並べ替えた順のまま、月が変わるところに見出しを入れ、地の上に区切りの線で並べる。
/// 探しているときは、上に見つかった数を出す。
class _Timeline extends StatelessWidget {
  const _Timeline({required this.memories, this.resultCount = false});

  final List<Memory> memories;

  /// 見つかった数を上に出すか (探しているとき)。
  final bool resultCount;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final children = <Widget>[
      if (resultCount)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Text(
            l.browseCommonResultCount(memories.length),
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ),
    ];
    DateTime? month;
    for (final m in memories) {
      final mMonth = DateTime(m.date.year, m.date.month);
      if (mMonth != month) {
        month = mMonth;
        children.add(
          SectionHeading(
            formatMonth(l, mMonth),
            padding: const EdgeInsets.fromLTRB(20, 20, 16, 4),
          ),
        );
      }
      children.add(_MemoryRow(memory: m));
    }
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: 88),
      children: children,
    );
  }
}

/// 思い出の写真だけを 3 列で並べる。押すと、その写真を大きく見る。
class _Album extends StatelessWidget {
  const _Album({
    required this.memories,
    required this.filtered,
    required this.onShowList,
  });

  final List<Memory> memories;
  final bool filtered;
  final VoidCallback onShowList;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    // 並べ替えた思い出の順に、1 つの思い出の写真は残した順
    final photos = [
      for (final m in memories)
        for (final (index, path) in m.photos.indexed)
          (memory: m, index: index, path: path),
    ];
    if (photos.isEmpty) {
      return NoMatch(
        key: const Key('memories.album.empty'),
        message: filtered
            ? l.browseMemoryAlbumFilteredEmpty
            : l.memoriesAlbumEmpty,
        actionLabel: l.memoriesShowTimeline,
        onClear: onShowList,
      );
    }
    return GridView.builder(
      key: const Key('memories.album'),
      padding: const EdgeInsets.fromLTRB(2, 0, 2, 88),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 2,
        crossAxisSpacing: 2,
      ),
      itemCount: photos.length,
      itemBuilder: (context, i) {
        final (:memory, :index, :path) = photos[i];
        void openPhoto() => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PhotoViewerScreen(
              photos: memory.photos,
              initialIndex: index,
              detailBuilder: (_) => MemoryDetailScreen(memoryId: memory.id),
            ),
          ),
        );
        // 写真だけでは何か分からないので、思い出の題と日付を読む
        return Semantics(
          label: [
            l.memoriesAlbumPhotoLabel(memory.title, formatDate(l, memory.date)),
            if (memory.photos.length > 1)
              l.memoryPhotoLabel(index + 1, memory.photos.length),
          ].join(l.listSeparator),
          button: true,
          excludeSemantics: true,
          onTap: openPhoto,
          child: InkWell(
            key: Key('memories.album.$i'),
            onTap: openPhoto,
            child: MemoryPhoto(path),
          ),
        );
      },
    );
  }
}

/// 行った場所の地図。同じ場所の思い出は 1 本のピンにまとめる。
class _MemoryMap extends ConsumerWidget {
  const _MemoryMap({
    required this.memories,
    required this.places,
    required this.plans,
    required this.onShowList,
    required this.onOpen,
  });

  final List<Memory> memories;
  final List<Place> places;
  final List<Plan> plans;
  final VoidCallback onShowList;
  final void Function(String memoryId) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final (:pins, :unplaced) = memoryPins(memories, places, plans: plans);
    if (pins.isEmpty) {
      return NoMatch(
        message: l.browseMemoryMapEmpty,
        actionLabel: l.memoriesShowTimeline,
        onClear: onShowList,
      );
    }
    final byPlace = {for (final p in pins) p.id: p};
    return Column(
      children: [
        if (unplaced > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              l.memoriesMapUnplaced(unplaced),
              key: const Key('memories.mapUnplaced'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        Expanded(
          child: ref.watch(mapViewBuilderProvider)(
            MapViewConfig(
              pins: [
                for (final p in pins)
                  MapPin(
                    id: p.id,
                    title: p.memories.length > 1
                        ? l.memoriesPinTitle(p.name, p.memories.length)
                        : p.name,
                    location: p.location,
                  ),
              ],
              onPinTap: (placeId) {
                final pin = byPlace[placeId];
                if (pin == null) return;
                if (pin.memories.length == 1) {
                  onOpen(pin.memories.single.id);
                } else {
                  _showPlaceMemories(context, pin);
                }
              },
            ),
          ),
        ),
      ],
    );
  }

  void _showPlaceMemories(BuildContext context, MemoryPin pin) {
    final l = context.l10n;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                l.memoriesAtPlace(pin.name),
                style: Theme.of(sheet).textTheme.titleMedium,
              ),
            ),
            for (final m in pin.memories)
              ListTile(
                key: Key('memories.atPlace.${m.id}'),
                leading: ListDate(m.date),
                title: Text(m.title),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(sheet).pop();
                  onOpen(m.id);
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// タイムラインの 1 行。左に日付、真ん中に題名と行った場所、右に最初の写真と「写真を足す」。
/// カードにのせず、地の上に置いて下に区切りの線を引く。
class _MemoryRow extends ConsumerWidget {
  const _MemoryRow({required this.memory});

  final Memory memory;

  /// 写真を選んで、そのまま足す (編集の画面を開かない)。
  Future<void> _addPhotos(WidgetRef ref) async {
    final picked = await ref.read(photoPickerProvider)();
    if (picked.isEmpty) return;
    await ref
        .read(appControllerProvider.notifier)
        .addMemoryPhotos(memory, picked);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final data = ref.watch(appControllerProvider).requireValue;
    // 行った場所 (消えた場所は除く)。先頭の場所を出し、残りは数にする
    final places = [for (final id in memory.placeIds) ?data.placeById(id)];
    final place = places.firstOrNull;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => MemoryDetailScreen(memoryId: memory.id),
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 72),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(4, 8, 0, 8),
                child: Row(
                  children: [
                    ListDate(memory.date),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            memory.title,
                            style: theme.listTileTheme.titleTextStyle,
                          ),
                          if (place != null)
                            Text(
                              places.length > 1
                                  ? l.memoryPlaceMore(
                                      place.name,
                                      places.length - 1,
                                    )
                                  : place.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.listTileTheme.subtitleTextStyle,
                            ),
                        ],
                      ),
                    ),
                    if (memory.photos.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      ClipRRect(
                        key: Key('memories.thumb.${memory.id}'),
                        borderRadius: BorderRadius.circular(4),
                        child: SizedBox.square(
                          dimension: 56,
                          child: MemoryPhoto(memory.photos.first),
                        ),
                      ),
                    ],
                    // 写真を足すボタンは、写真の上に重ねず、行の右に置く (右下の追加ボタンと重ならないように)
                    IconButton(
                      key: Key('memories.addPhoto.${memory.id}'),
                      tooltip: l.memoriesAddPhotoTooltip,
                      color: theme.colorScheme.primary,
                      icon: const Icon(Icons.add_a_photo_outlined),
                      onPressed: () => _addPhotos(ref),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Divider(height: 1),
        ],
      ),
    );
  }
}
