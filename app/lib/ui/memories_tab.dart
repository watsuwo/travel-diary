import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:material_ui/material_ui.dart';

import '../data/list_settings_store.dart';
import '../domain/list_filters.dart';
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
import 'memory_detail_screen.dart';
import 'memory_photo.dart';
import 'ticket.dart';
import 'app_mark.dart';
import 'delete_actions.dart';
import 'pull_to_refresh.dart';

/// 09 アルバム (思い出)。タイムライン (月ごとの見出しを付けた新しい順) で並べる
/// (docs/DESIGN.md の「09 アルバム: タイムライン」)。
class MemoriesTab extends ConsumerStatefulWidget {
  const MemoriesTab({super.key});

  @override
  ConsumerState<MemoriesTab> createState() => _MemoriesTabState();
}

class _MemoriesTabState extends ConsumerState<MemoriesTab> {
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
    // 年で絞り、検索の文字で絞り、並べ替える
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
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: SortChip(
                      key: const Key('memories.sort'),
                      label: sortLabel,
                      tooltip: '${l.listSortTitle}${l.listSeparator}$sortLabel',
                      onPressed: _chooseSort,
                    ),
                  ),
                ),
                Expanded(
                  child: searching && memories.isEmpty
                      ? NoMatch(
                          message: l.memoriesNoMatch,
                          actionLabel: year == null
                              ? l.searchClearTooltip
                              : l.browseMemoryShowAllYears,
                          onClear: year == null
                              ? () => setState(_search.clear)
                              : () => setState(() => _year = null),
                        )
                      : _Timeline(memories: memories, resultCount: searching),
                ),
              ],
            ),
    );
  }
}

/// タイムライン。並べ替えた順のまま、月が変わるところに見出しを入れ、行ったおでかけの切符を並べる。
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
