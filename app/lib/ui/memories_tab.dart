import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:material_ui/material_ui.dart';

import '../data/list_settings_store.dart';
import '../domain/list_filters.dart';
import '../domain/memory_views.dart';
import '../domain/models.dart';
import '../state/app_controller.dart';
import 'empty_guide.dart';
import 'format.dart';
import 'l10n.dart';
import 'photo_upload_progress.dart';
import 'memory_photo_actions.dart';
import 'list_filter_widgets.dart';
import 'section_heading.dart';
import 'make_memory_screen.dart' show MakeMemoryScreen;
import 'map_view.dart';
import 'memory_detail_screen.dart';
import 'memory_photo.dart';
import 'photo_viewer_screen.dart';
import 'ticket.dart';
import 'app_mark.dart';
import 'delete_actions.dart';
import 'pull_to_refresh.dart';
import 'record_screen.dart';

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
    // 年をまたいだ思い出 (12/30〜1/2 の旅行) は、どちらの年にも入れる
    final years = ({
      for (final m in data.memories) ...{m.date.year, m.lastDay.year},
    }.toList()..sort((a, b) => b.compareTo(a)));
    // 絞り込んでいた年の思い出がなくなったら (消した・日付を直した)、すべてに戻す
    final year = years.contains(_year) ? _year : null;
    // 年で絞り、検索の文字で絞り、並べ替える (タイムライン・アルバム・地図のどれにも同じものを出す)
    final memories = filterMemories(
      [
        for (final m in data.memories)
          if (year == null || m.date.year == year || m.lastDay.year == year) m,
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
              pose: PairPose.camera,
              title: l.memoriesEmpty,
              // ペアを解除したあとは新しく足せないので、説明も「思い出を追加」も出さない
              body: data.pair?.isUnpaired == false ? l.memoriesFirstHint : null,
              action: data.pair?.isUnpaired == false
                  ? FilledButton.icon(
                      key: const Key('memories.add'),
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
                      year: year,
                    ),
                    _View.album => _Album(
                      memories: memories,
                      filtered: searching || year != null,
                      onShowList: _showTimeline,
                    ),
                    _View.map => _MemoryMap(
                      memories: memories,
                      places: data.places,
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

/// タイムライン。並べ替えた順のまま、月が変わるところに見出しを入れ、行ったおでかけの切符を並べる。
/// 探しているときは、上に見つかった数を出す。
class _Timeline extends StatelessWidget {
  const _Timeline({
    required this.memories,
    this.resultCount = false,
    this.year,
  });

  final List<Memory> memories;

  /// 絞り込んでいる年。いちばん上の「おでかけの記録」は、この年の記録を開く。
  final int? year;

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
        )
      else
        RecordEntry(
          key: const Key('memories.record'),
          year: year,
          padding: const EdgeInsets.fromLTRB(20, 12, 16, 4),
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
    return PullToRefresh(
      child: ListView(
        physics: refreshPhysics,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.only(bottom: 88),
        children: children,
      ),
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
    return PullToRefresh(
      child: GridView.builder(
        physics: refreshPhysics,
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
                memoryId: memory.id,
                initialIndex: index,
                detailBuilder: (_) => MemoryDetailScreen(memoryId: memory.id),
              ),
            ),
          );
          // 写真だけでは何か分からないので、思い出の題と日付を読む
          return Semantics(
            label: [
              l.memoriesAlbumPhotoLabel(
                memory.title,
                formatMemoryDates(l, memory),
              ),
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
      ),
    );
  }
}

/// 行った場所の地図。同じ場所の思い出は 1 本のピンにまとめる。
class _MemoryMap extends ConsumerWidget {
  const _MemoryMap({
    required this.memories,
    required this.places,
    required this.onShowList,
    required this.onOpen,
  });

  final List<Memory> memories;
  final List<Place> places;
  final VoidCallback onShowList;
  final void Function(String memoryId) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final (:pins, :unplaced) = memoryPins(memories, places);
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

/// タイムラインの 1 枚。行ったおでかけの切符の形にし、写真があれば切符の上に横長に貼る
/// (2026-12-10。前は地の上の 1 行に小さな正方形のサムネを置いただけで、写真が見えず、ダサく見えた)。
/// 切符には日付と題名 (同じ行)・行った場所 (題名と同じなら出さない) と「写真を足す」を置く。
class _MemoryRow extends ConsumerWidget {
  const _MemoryRow({required this.memory});

  final Memory memory;

  /// 写真を選んで、そのまま足す (編集の画面を開かない)。
  /// 準備しているあいだと送っているあいだは、切符の中に進み具合を出す。
  Future<void> _addPhotos(BuildContext context, WidgetRef ref) =>
      addPhotosToMemory(context, ref, memory.id);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final data = ref.watch(appControllerProvider).requireValue;
    // 行った場所 (消えた場所は除く)。名前を全部つないで出す。題名と同じ名前だけなら出さない
    final placeText = memoryPlacesText(l, [
      for (final id in memory.placeIds) ?data.placeById(id)?.name,
    ], title: memory.title);
    final title = Text(
      memory.title,
      style: theme.textTheme.titleMedium?.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        height: 1.35,
      ),
    );
    void open() => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MemoryDetailScreen(memoryId: memory.id),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Stack(
        children: [
          TicketFace(
            key: Key('memories.ticket.${memory.id}'),
            onTap: open,
            onLongPress: () {
              longPressFeedback();
              confirmDeleteMemory(context, ref, memory);
            },
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
            semanticLabel: [
              memory.title,
              formatMemoryDates(l, memory, withYear: true),
              ?placeText,
            ].join(l.listSeparator),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (memory.photos.isNotEmpty) ...[
                  ClipRRect(
                    key: Key('memories.thumb.${memory.id}'),
                    borderRadius: BorderRadius.circular(4),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          MemoryPhoto(memory.photos.first),
                          // 2 枚以上なら、右下に枚数を小さく出す (写真の上なので、黒い地に白い字)
                          if (memory.photos.length > 1)
                            PositionedDirectional(
                              end: 8,
                              bottom: 8,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.6),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  child: Text(
                                    l.memoriesPhotoCount(memory.photos.length),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Padding(
                  // 右上の「写真を足す」のボタンの分を空ける
                  padding: const EdgeInsetsDirectional.only(start: 4, end: 44),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 題名は日付の右に並べる (2026-12-11。前は日付の下の行で、間に通し番号もあった)。
                      // 文字を大きくして横に入らないときだけ、日付の下に置く
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final inline =
                              constraints.maxWidth >= 260 &&
                              MediaQuery.textScalerOf(context).scale(10) <= 13;
                          if (inline) {
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                TicketDate(memory.date, size: 22),
                                const SizedBox(width: 12),
                                Expanded(child: title),
                              ],
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TicketDate(memory.date, size: 22),
                              const SizedBox(height: 4),
                              title,
                            ],
                          );
                        },
                      ),
                      // 何日も続いたお出かけは「12月29日(火)まで」を添える
                      if (memory.multiDay)
                        Text(
                          l.planUntil(formatDate(l, memory.lastDay)),
                          key: Key('memories.period.${memory.id}'),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                      if (placeText != null) ...[
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 1),
                              child: Icon(
                                Icons.place_outlined,
                                size: 16,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                placeText,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      PhotoUploadProgressBar(
                        memoryId: memory.id,
                        padding: const EdgeInsets.only(top: 8),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // 写真を足すボタンは、切符の文字の段の右に置く (写真の上に重ねず、右下の追加ボタンとも重ならない)。
          // 切符の読み上げとは別に押せるよう、切符の外に重ねる
          PositionedDirectional(
            end: 4,
            bottom: 6,
            child: IconButton(
              key: Key('memories.addPhoto.${memory.id}'),
              tooltip: l.memoriesAddPhotoTooltip,
              color: scheme.primary,
              icon: const Icon(Icons.add_a_photo_outlined),
              onPressed: () => _addPhotos(context, ref),
            ),
          ),
        ],
      ),
    );
  }
}
