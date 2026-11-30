import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/memory_views.dart';
import '../domain/models.dart';
import '../state/app_controller.dart';
import 'format.dart';
import 'l10n.dart';
import 'section_heading.dart';
import 'map_view.dart';
import 'make_memory_screen.dart' show photoPickerProvider;
import 'memory_detail_screen.dart';
import 'memory_photo.dart';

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
    final memories = year == null
        ? data.memories
        : [
            for (final m in data.memories)
              if (m.date.year == year) m,
          ];
    return Scaffold(
      body: data.memories.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(l.memoriesEmpty, textAlign: TextAlign.center),
              ),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<_View>(
                      key: const Key('memories.view'),
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: _View.timeline,
                          label: Text(l.memoriesViewTimeline),
                        ),
                        ButtonSegment(
                          value: _View.album,
                          label: Text(l.memoriesViewAlbum),
                        ),
                        ButtonSegment(
                          value: _View.map,
                          label: Text(l.memoriesViewMap),
                        ),
                      ],
                      selected: {_view},
                      onSelectionChanged: (v) =>
                          setState(() => _view = v.single),
                    ),
                  ),
                ),
                if (years.length > 1)
                  SingleChildScrollView(
                    key: const Key('memories.years'),
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Row(
                      children: [
                        for (final y in [null, ...years])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              key: Key('memories.year.${y ?? 'all'}'),
                              label: Text(
                                y == null
                                    ? l.memoriesYearAll
                                    : l.memoriesYear(y),
                              ),
                              selected: year == y,
                              onSelected: (_) => setState(() => _year = y),
                            ),
                          ),
                      ],
                    ),
                  ),
                Expanded(
                  child: switch (_view) {
                    _View.timeline => _Timeline(memories: memories),
                    _View.album => _Album(
                      memories: memories,
                      onOpen: _openMemory,
                    ),
                    _View.map => _MemoryMap(
                      memories: memories,
                      places: data.places,
                      plans: data.plans,
                      onOpen: _openMemory,
                    ),
                  },
                ),
              ],
            ),
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.memories});

  final List<Memory> memories;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final children = <Widget>[];
    DateTime? month;
    for (final m in newestFirst(memories)) {
      final mMonth = DateTime(m.date.year, m.date.month);
      if (mMonth != month) {
        month = mMonth;
        children.add(
          SectionHeading(
            formatMonth(l, mMonth),
            padding: const EdgeInsets.fromLTRB(20, 20, 16, 8),
          ),
        );
      }
      children.add(_MemoryCard(memory: m));
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 88),
      children: children,
    );
  }
}

/// 思い出の写真だけを 3 列で並べる。押すと、その写真の思い出を開く。
class _Album extends StatelessWidget {
  const _Album({required this.memories, required this.onOpen});

  final List<Memory> memories;
  final void Function(String memoryId) onOpen;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final photos = albumPhotos(memories);
    if (photos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            l.memoriesAlbumEmpty,
            key: const Key('memories.album.empty'),
            textAlign: TextAlign.center,
          ),
        ),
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
        final (:memory, :path) = photos[i];
        // 写真だけでは何か分からないので、思い出の題と日付を読む
        return Semantics(
          label: l.memoriesAlbumPhotoLabel(
            memory.title,
            formatDate(l, memory.date),
          ),
          button: true,
          excludeSemantics: true,
          onTap: () => onOpen(memory.id),
          child: InkWell(
            key: Key('memories.album.$i'),
            onTap: () => onOpen(memory.id),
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
    required this.onOpen,
  });

  final List<Memory> memories;
  final List<Place> places;
  final List<Plan> plans;
  final void Function(String memoryId) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final (:pins, :unplaced) = memoryPins(memories, places, plans: plans);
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
                title: Text(m.title),
                subtitle: Text(formatDate(l, m.date)),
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

class _MemoryCard extends ConsumerWidget {
  const _MemoryCard({required this.memory});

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
    final scheme = Theme.of(context).colorScheme;
    final data = ref.watch(appControllerProvider).requireValue;
    // 行った場所 (消えた場所は除く)。サムネと 2 行目には先頭の場所を出し、残りは数にする
    final places = [for (final id in memory.placeIds) ?data.placeById(id)];
    final place = places.firstOrNull;
    final addButton = IconButton.filledTonal(
      key: Key('memories.addPhoto.${memory.id}'),
      tooltip: l.memoriesAddPhotoTooltip,
      icon: const Icon(Icons.add_a_photo_outlined),
      onPressed: () => _addPhotos(ref),
    );
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => MemoryDetailScreen(memoryId: memory.id),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (memory.photos.isNotEmpty)
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    MemoryPhoto(memory.photos.first),
                    Positioned(right: 4, bottom: 4, child: addButton),
                  ],
                ),
              ),
            ListTile(
              // 写真がないときは、行った場所のタグのアイコン (場所がなければ日付) を、サムネの代わりに出す
              leading: memory.photos.isNotEmpty
                  ? null
                  : Container(
                      key: Key('memories.thumb.${memory.id}'),
                      width: 56,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: scheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: place != null
                          ? Icon(placeTagIcon(place.tag), color: scheme.primary)
                          : Text(
                              '${memory.date.month}/${memory.date.day}',
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(
                                    color: scheme.onSecondaryContainer,
                                  ),
                            ),
                    ),
              trailing: memory.photos.isNotEmpty ? null : addButton,
              title: Text(memory.title),
              subtitle: Text(
                [
                  formatDate(l, memory.date),
                  if (place != null && memory.photos.isEmpty)
                    places.length > 1
                        ? l.memoryPlaceMore(place.name, places.length - 1)
                        : place.name,
                  if (memory.photos.length > 1)
                    l.memoriesPhotoCount(memory.photos.length),
                  if (memory.note.isNotEmpty) memory.note,
                ].join(l.listSeparator),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
