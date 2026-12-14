import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/photo_picker.dart';

import 'package:material_ui/material_ui.dart';

import '../state/app_controller.dart';
import 'app_mark.dart';
import 'delete_actions.dart';
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'memory_photo.dart';
import 'more_menu.dart';
import 'photo_viewer_screen.dart';
import 'place_detail_screen.dart';
import 'section_heading.dart';
import 'theme.dart';
import 'ticket.dart';

/// 思い出の詳細。右上から編集・削除する。
class MemoryDetailScreen extends ConsumerWidget {
  const MemoryDetailScreen({super.key, required this.memoryId});

  final String memoryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
    Future<void> addPhoto() async {
      final picked = await ref.read(photoPickerProvider)();
      if (picked.isEmpty || !context.mounted) return;
      final current = ref
          .read(appControllerProvider)
          .value
          ?.memoryById(memoryId);
      if (current == null) return;
      await ref
          .read(appControllerProvider.notifier)
          .addMemoryPhotos(current, picked);
    }

    return Scaffold(
      appBar: WaveAppBar(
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
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: CustomScrollView(
              slivers: [
                if (memory.photos.isNotEmpty)
                  SliverToBoxAdapter(
                    child: AspectRatio(
                      aspectRatio: 16 / 10,
                      child: _PhotoTile(
                        photos: memory.photos,
                        memoryId: memory.id,
                        index: 0,
                      ),
                    ),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  sliver: SliverList.list(
                    children: [
                      TicketDate(memory.date, size: 23, withYear: true),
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
                      const SizedBox(height: 22),
                      if (memory.photos.isEmpty)
                        _AddPhotoFrame(onTap: addPhoto)
                      else
                        OutlinedButton.icon(
                          key: const Key('memory.addPhoto'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48),
                            shape: const StadiumBorder(),
                          ),
                          icon: const Icon(Icons.add_a_photo_outlined),
                          label: Text(l.memoriesAddPhotoTooltip),
                          onPressed: addPhoto,
                        ),
                      if (memory.photos.length > 1)
                        SectionHeading(
                          l.memoriesPhotoCount(memory.photos.length),
                          padding: const EdgeInsets.fromLTRB(0, 28, 0, 8),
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
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 160,
                            mainAxisSpacing: 4,
                            crossAxisSpacing: 4,
                          ),
                      itemCount: memory.photos.length - 1,
                      itemBuilder: (_, i) => _PhotoTile(
                        photos: memory.photos,
                        memoryId: memory.id,
                        index: i + 1,
                        thumbnail: true,
                      ),
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 32)),
              ],
            ),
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

/// 思い出の写真の 1 枚。押すと大きく見る画面を開く。
class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    required this.photos,
    required this.memoryId,
    required this.index,
    this.thumbnail = false,
  });

  final List<String> photos;
  final String memoryId;
  final int index;

  /// 一覧の小さな 1 枚。角を丸め、縮めて読み込む。
  final bool thumbnail;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    image: true,
    label: context.l10n.memoryPhotoLabel(index + 1, photos.length),
    child: ClipRRect(
      borderRadius: thumbnail ? BorderRadius.circular(6) : BorderRadius.zero,
      child: InkWell(
        key: Key('memory.photo.$index'),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                PhotoViewerScreen(memoryId: memoryId, initialIndex: index),
          ),
        ),
        child: ExcludeSemantics(
          child: MemoryPhoto(
            photos[index],
            cacheWidth: thumbnail ? _thumbnailCacheWidth(context) : null,
          ),
        ),
      ),
    ),
  );
}

/// 一覧の 1 枚を読み込む幅 (画素)。もとの大きさのまま並べると、枚数が多いときにメモリーを使いすぎる。
int _thumbnailCacheWidth(BuildContext context) =>
    (160 * MediaQuery.devicePixelRatioOf(context)).ceil();
