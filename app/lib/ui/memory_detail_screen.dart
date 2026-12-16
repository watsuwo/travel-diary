import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../state/app_controller.dart';
import '../state/photo_activity.dart';
import 'app_mark.dart';
import 'confirm.dart';
import 'delete_actions.dart';
import 'format.dart';
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'memory_photo.dart';
import 'memory_photo_actions.dart';
import 'photo_upload_progress.dart';
import 'more_menu.dart';
import 'photo_viewer_screen.dart';
import 'place_detail_screen.dart';
import 'section_heading.dart';
import 'theme.dart';
import 'ticket.dart';
import 'pull_to_refresh.dart';

/// 思い出の詳細。写真の足す・選ぶ・端末に保存・共有・削除はここでする (編集の画面では写真を変えない)。
/// 右上の「選択」で写真を選び、下のバーでまとめて操作する。「⋯」は思い出の編集・削除だけ。
class MemoryDetailScreen extends ConsumerStatefulWidget {
  const MemoryDetailScreen({super.key, required this.memoryId});

  final String memoryId;

  @override
  ConsumerState<MemoryDetailScreen> createState() => _MemoryDetailScreenState();
}

class _MemoryDetailScreenState extends ConsumerState<MemoryDetailScreen> {
  /// 選んでいる写真。null なら選んでいない。
  Set<String>? _selected;

  String get memoryId => widget.memoryId;

  void _toggle(String photo) => setState(() {
    final selected = {...?_selected};
    if (!selected.remove(photo)) selected.add(photo);
    _selected = selected;
  });

  void _endSelect() => setState(() => _selected = null);

  /// 選んだ写真を、思い出の中の順に並べる。
  List<String> _selectedInOrder(Memory memory) => [
    for (final p in memory.photos)
      if (_selected?.contains(p) ?? false) p,
  ];

  Future<void> _save(Memory memory, List<String> photos) async {
    final saved = await saveMemoryPhotos(context, ref, memory, photos);
    if (!mounted) return;
    // やめた・保存できなかった写真は選んだままにして、もう一度押せば続きから保存できるようにする
    final rest = {...?_selected}.difference(saved);
    if (rest.isEmpty) {
      _endSelect();
    } else {
      setState(() => _selected = rest);
    }
  }

  Future<void> _share(List<String> photos, Rect? origin) async {
    await shareMemoryPhotos(context, ref, photos, origin: origin);
    if (mounted) _endSelect();
  }

  Future<void> _delete(Memory memory, List<String> photos) async {
    final l = context.l10n;
    if (!await confirmDelete(
      context,
      title: l.memoryPhotosDeleteTitle(photos.length),
      body: l.memoryPhotosDeleteBody,
    )) {
      return;
    }
    // 手元ではすぐ消えるので、サーバーを待たずに選ぶのをやめる。届いたかは下のバーで知らせる
    final write = ref
        .read(appControllerProvider.notifier)
        .removeMemoryPhotos(memory, photos.toSet());
    _endSelect();
    await ref
        .read(photoActivityProvider.notifier)
        .trackDelete(memory.id, photos.length, write);
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appControllerProvider).requireValue;
    final memory = data.memoryById(memoryId);
    final l = context.l10n;
    if (memory == null) {
      return Scaffold(
        appBar: WaveAppBar(title: Text(l.tabMemories)),
        body: Center(child: Text(l.memoryDeleted)),
      );
    }
    final theme = Theme.of(context);
    final places = [for (final id in memory.placeIds) ?data.placeById(id)];
    // 消えた写真 (相手が消した・ここで消した) は、選んだものから外す
    final selected = _selected?.intersection(memory.photos.toSet());
    final selecting = selected != null;
    Future<void> addPhoto() => addPhotosToMemory(context, ref, memoryId);

    Widget tile(int index, {bool thumbnail = false}) {
      final photo = memory.photos[index];
      return _PhotoTile(
        memoryId: memory.id,
        photos: memory.photos,
        index: index,
        thumbnail: thumbnail,
        selected: selecting ? selected.contains(photo) : null,
        onTap: selecting
            ? () => _toggle(photo)
            : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PhotoViewerScreen(
                    memoryId: memory.id,
                    initialIndex: index,
                  ),
                ),
              ),
        // 長押しで、その写真を選んだ状態で選び始める
        onLongPress: selecting
            ? null
            : () => setState(() => _selected = {photo}),
      );
    }

    final allSelected = selecting && selected.length == memory.photos.length;
    final appBar = selecting
        ? AppBar(
            key: const Key('memory.selectBar'),
            leading: IconButton(
              key: const Key('memory.endSelect'),
              tooltip: l.memoryPhotosEndSelectTooltip,
              icon: const Icon(Icons.close),
              onPressed: _endSelect,
            ),
            title: Text(l.memoryPhotosSelectedCount(selected.length)),
            actions: [
              TextButton(
                key: const Key('memory.selectAll'),
                // 濃い見出しの上なので、文字は見出しと同じ白にする (前は地の色と同じで見えなかった)
                style: TextButton.styleFrom(
                  foregroundColor:
                      Theme.of(context).appBarTheme.foregroundColor ??
                      Colors.white,
                  minimumSize: const Size(48, 48),
                ),
                onPressed: () => setState(
                  () => _selected = allSelected ? {} : memory.photos.toSet(),
                ),
                child: Text(
                  allSelected
                      ? l.memoryPhotosDeselectAll
                      : l.memoryPhotosSelectAll,
                ),
              ),
            ],
          )
        : WaveAppBar(
            title: Text(l.tabMemories),
            actions: [
              if (MediaQuery.sizeOf(context).width >= 360 &&
                  MediaQuery.textScalerOf(context).scale(22) < 29)
                const WalkingPair(PairPose.camera, width: 80),
              MoreMenu(
                keyPrefix: 'memory',
                onEdit: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MakeMemoryScreen(editing: memory),
                  ),
                ),
                onDelete: () async {
                  if (await confirmDeleteMemory(context, ref, memory) &&
                      context.mounted) {
                    Navigator.of(context).pop();
                  }
                },
              ),
            ],
          );

    final chosen = _selectedInOrder(memory);
    return PopScope(
      // 選んでいるときの戻る操作は、選ぶのをやめるだけにする
      canPop: !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _endSelect();
      },
      child: Scaffold(
        appBar: appBar,
        bottomNavigationBar: selecting
            ? _SelectionBar(
                count: chosen.length,
                onSave: () => _save(memory, chosen),
                onShare: (origin) => _share(chosen, origin),
                onDelete: () => _delete(memory, chosen),
              )
            // 写真を足す・消すときの進み具合 (スクロールしても隠れないよう、下に固定する)
            : PhotoActivityBar(memoryId: memory.id),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: PullToRefresh(
                enabled: !selecting,
                child: CustomScrollView(
                  physics: refreshPhysics,
                  slivers: [
                    // 選んでいるときは、写真だけを同じ大きさの一覧に並べる (上の大きな 1 枚も同じ一覧に入れ、
                    // 「すべて選択」で何が選ばれるかが見て分かるように。題や行った場所は隠す)
                    if (selecting) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                          child: Text(
                            l.memoryPhotosSelectHint,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                      SliverPadding(
                        key: const Key('memory.photos'),
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                        sliver: SliverGrid.builder(
                          gridDelegate: _grid,
                          itemCount: memory.photos.length,
                          itemBuilder: (_, i) => tile(i, thumbnail: true),
                        ),
                      ),
                    ] else ...[
                      if (memory.photos.isNotEmpty)
                        SliverToBoxAdapter(
                          child: AspectRatio(
                            aspectRatio: 16 / 10,
                            child: tile(0),
                          ),
                        ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                        sliver: SliverList.list(
                          children: [
                            TicketDate(memory.date, size: 23, withYear: true),
                            // 何日も続いたお出かけは「12月29日(火)まで」を添える
                            if (memory.multiDay)
                              Text(
                                l.planUntil(formatDate(l, memory.lastDay)),
                                key: const Key('memory.period'),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            const SizedBox(height: 8),
                            Text(
                              memory.title,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (places.isNotEmpty) ...[
                              SectionHeading(
                                l.memoryPlaceHeading,
                                padding: const EdgeInsets.fromLTRB(0, 20, 0, 4),
                              ),
                              for (final place in places)
                                _PlaceRow(
                                  key: Key('memory.place.${place.id}'),
                                  name: place.name,
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          PlaceDetailScreen(placeId: place.id),
                                    ),
                                  ),
                                ),
                            ],
                            ...[
                              const SizedBox(height: 22),
                              if (memory.photos.isEmpty)
                                _AddPhotoFrame(onTap: addPhoto)
                              else
                                // 写真の 2 つの操作を、動詞のボタンで並べる (2026-12-16。前は右上の「選択」で、
                                // 押すと何ができるか分からなかった)。「端末に保存」は全部を選んだ状態で始め、
                                // 要らない写真だけ外す (いちばん多いのは、全部を保存したいとき)
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        key: const Key('memory.addPhoto'),
                                        style: OutlinedButton.styleFrom(
                                          minimumSize: const Size(0, 48),
                                          shape: const StadiumBorder(),
                                        ),
                                        icon: const Icon(
                                          Icons.add_a_photo_outlined,
                                        ),
                                        label: Text(l.memoriesAddPhotoTooltip),
                                        onPressed: addPhoto,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        key: const Key('memory.savePhotos'),
                                        style: OutlinedButton.styleFrom(
                                          minimumSize: const Size(0, 48),
                                          shape: const StadiumBorder(),
                                        ),
                                        icon: const Icon(
                                          Icons.download_outlined,
                                        ),
                                        label: Text(l.memoryPhotosSave),
                                        // 何も選ばずに始め、保存したい写真を押して選ぶ
                                        onPressed: () =>
                                            setState(() => _selected = {}),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                            if (memory.photos.length > 1)
                              Padding(
                                padding: const EdgeInsets.only(top: 20),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: SectionHeading(
                                        l.memoriesPhotoCount(
                                          memory.photos.length,
                                        ),
                                        padding: const EdgeInsets.fromLTRB(
                                          0,
                                          8,
                                          0,
                                          8,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      // 2 枚目からは、縦にスクロールする 3 列の一覧 (2026-12-14。前は横にめくる帯で、
                      // 枚数が多いと端まで送るのが大変だった)。見えるところだけ読み込む
                      if (memory.photos.length > 1)
                        SliverPadding(
                          key: const Key('memory.photos'),
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          sliver: SliverGrid.builder(
                            gridDelegate: _grid,
                            itemCount: memory.photos.length - 1,
                            itemBuilder: (_, i) => tile(i + 1, thumbnail: true),
                          ),
                        ),
                    ],
                    const SliverToBoxAdapter(child: SizedBox(height: 32)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 写真を選んでいるときの下のバー。主な操作の「N枚を端末に保存」を大きく、共有と削除はアイコンで
/// 右に置く (削除は右端に離す)。何も選んでいなければ押せない。
class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.count,
    required this.onSave,
    required this.onShare,
    required this.onDelete,
  });

  final int count;
  final VoidCallback onSave;
  final void Function(Rect? origin) onShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final enabled = count > 0;
    return Material(
      color: scheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  key: const Key('memory.selected.save'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.download_outlined),
                  label: Text(
                    enabled
                        ? l.memoryPhotosSaveCount(count)
                        : l.memoryPhotosSave,
                  ),
                  onPressed: enabled ? onSave : null,
                ),
              ),
              const SizedBox(width: 8),
              Builder(
                builder: (button) => IconButton(
                  key: const Key('memory.selected.share'),
                  tooltip: l.memoryPhotosShare,
                  style: IconButton.styleFrom(minimumSize: const Size(52, 52)),
                  icon: Icon(Icons.adaptive.share),
                  onPressed: enabled ? () => onShare(originOf(button)) : null,
                ),
              ),
              IconButton(
                key: const Key('memory.selected.delete'),
                tooltip: l.commonDeleteTooltip,
                style: IconButton.styleFrom(
                  foregroundColor: scheme.error,
                  minimumSize: const Size(52, 52),
                ),
                icon: const Icon(Icons.delete_outline),
                onPressed: enabled ? onDelete : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 行った場所の 1 行。地の上に置き、下に区切りの線を引く。
class _PlaceRow extends StatelessWidget {
  const _PlaceRow({super.key, required this.name, required this.onTap});

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.place_outlined, size: 20, color: scheme.onSurface),
                  const SizedBox(width: 8),
                  Expanded(child: Text(name, style: theme.textTheme.bodyLarge)),
                  Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                ],
              ),
            ),
          ),
        ),
        const Divider(height: 1),
      ],
    );
  }
}

/// 写真がない思い出の、「写真を足す」の枠 (写真が入る場所と、押すと足せることを一度に見せる)。
class _AddPhotoFrame extends StatelessWidget {
  const _AddPhotoFrame({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('memory.addPhoto'),
        onTap: onTap,
        child: SizedBox(
          height: 120,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add_a_photo_outlined, color: scheme.primary, size: 28),
              const SizedBox(height: 8),
              Text(
                context.l10n.memoriesAddPhotoTooltip,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 思い出の写真の 1 枚。選んでいるときは、押すと選ぶ・外す。
class _PhotoTile extends ConsumerWidget {
  const _PhotoTile({
    required this.memoryId,
    required this.photos,
    required this.index,
    required this.onTap,
    this.onLongPress,
    this.thumbnail = false,
    this.selected,
  });

  final String memoryId;
  final List<String> photos;
  final int index;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// 一覧の小さな 1 枚。角を丸め、縮めて読み込む。
  final bool thumbnail;

  /// 選んでいるときは、この写真を選んだか。選んでいなければ null。
  final bool? selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = this.selected;
    final path = photos[index];
    final label = context.l10n.memoryPhotoLabel(index + 1, photos.length);
    return ValueListenableBuilder(
      valueListenable: ref.watch(photoStoreProvider).pendingPhotos,
      // まだ相手に届いていない写真は、読み上げに「送っています」を添える
      builder: (context, pending, child) => Semantics(
        button: true,
        image: true,
        selected: selected,
        label: pending.containsKey(path)
            ? context.l10n.memoryPhotoUnsent(label)
            : label,
        child: child,
      ),
      child: ClipRRect(
        borderRadius: thumbnail ? BorderRadius.circular(6) : BorderRadius.zero,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ExcludeSemantics(
              child: MemoryPhoto(
                photos[index],
                cacheWidth: thumbnail ? _thumbnailCacheWidth(context) : null,
              ),
            ),
            if (selected == true) const ColoredBox(color: Color(0x33000000)),
            if (selected != null)
              Positioned(
                top: 6,
                right: 6,
                child: ExcludeSemantics(
                  child: _SelectMark(
                    selected: selected,
                    key: selected ? Key('memory.photo.$index.check') : null,
                  ),
                ),
              ),
            Positioned(
              right: 6,
              bottom: 6,
              child: ExcludeSemantics(
                child: PhotoUnsentBadge(path: path, memoryId: memoryId),
              ),
            ),
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                key: Key('memory.photo.$index'),
                onTap: onTap,
                onLongPress: onLongPress,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 写真を選んでいるときの右上の丸。選んだ写真はミントの地に濃い青緑のチェック
/// (DESIGN.md の「選択中の面・文字」)。写真の上でも見えるよう白い縁と影を付ける。
class _SelectMark extends StatelessWidget {
  const _SelectMark({required this.selected, super.key});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? scheme.secondaryContainer : const Color(0x33000000),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 3)],
      ),
      child: selected
          ? Icon(Icons.check, size: 16, color: scheme.onSecondaryContainer)
          : null,
    );
  }
}

/// 写真の 3 列の一覧の並べ方。
const _grid = SliverGridDelegateWithMaxCrossAxisExtent(
  maxCrossAxisExtent: 160,
  mainAxisSpacing: 4,
  crossAxisSpacing: 4,
);

/// 一覧の 1 枚を読み込む幅 (画素)。もとの大きさのまま並べると、枚数が多いときにメモリーを使いすぎる。
int _thumbnailCacheWidth(BuildContext context) =>
    (160 * MediaQuery.devicePixelRatioOf(context)).ceil();
