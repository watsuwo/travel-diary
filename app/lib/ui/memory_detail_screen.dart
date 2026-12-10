import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/photo_picker.dart';

import 'package:material_ui/material_ui.dart';

import '../domain/memory_views.dart';
import '../state/app_controller.dart';
import 'app_mark.dart';
import 'confirm.dart';
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'memory_photo.dart';
import 'photo_viewer_screen.dart';
import 'place_detail_screen.dart';
import 'section_heading.dart';
import 'theme.dart';
import 'ticket.dart';

enum _MemoryAction { edit, delete }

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
        appBar: AppBar(),
        body: Center(child: Text(l.memoryDeleted)),
      );
    }
    final author = data.pair?.names[memory.createdBy];
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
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
      appBar: AppBar(
        title: Text(l.tabMemories),
        actions: [
          if (MediaQuery.sizeOf(context).width >= 360 &&
              MediaQuery.textScalerOf(context).scale(22) < 29)
            const WalkingPair(PairPose.camera, width: 80),
          PopupMenuButton<_MemoryAction>(
            key: const Key('memory.more'),
            icon: const Icon(Icons.more_horiz),
            onSelected: (action) async {
              if (action == _MemoryAction.edit) {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MakeMemoryScreen(editing: memory),
                  ),
                );
                return;
              }
              final confirmed = await confirmDelete(
                context,
                title: l.memoryDeleteTitle(memory.title),
                body: l.memoryDeleteConfirm,
              );
              if (!confirmed || !context.mounted) return;
              await ref
                  .read(appControllerProvider.notifier)
                  .deleteMemory(memory.id);
              if (context.mounted) Navigator.of(context).pop();
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                key: const Key('memory.edit'),
                value: _MemoryAction.edit,
                child: Text(l.commonEditTooltip),
              ),
              PopupMenuItem(
                key: const Key('memory.delete'),
                value: _MemoryAction.delete,
                child: Text(
                  l.commonDeleteTooltip,
                  style: TextStyle(color: scheme.error),
                ),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                if (memory.photos.isNotEmpty) _Photos(memory.photos),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TicketDate(
                              memory.date,
                              size: 23,
                              withYear: true,
                            ),
                          ),
                          const SizedBox(width: 8),
                          TicketNumber(
                            memoryNumber(data.memories, memory),
                            color: scheme.tertiary,
                          ),
                        ],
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
                      if (author != null && author.isNotEmpty) ...[
                        const SizedBox(height: 12),

                        Text(
                          l.memoryAuthor(author),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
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

/// 最初の写真は見開き、続きは横にめくれるサムネイルで表示する。
class _Photos extends StatelessWidget {
  const _Photos(this.photos);

  final List<String> photos;

  @override
  Widget build(BuildContext context) {
    Widget photo(int index) => Semantics(
      button: true,
      image: true,
      label: context.l10n.memoryPhotoLabel(index + 1, photos.length),
      child: ClipRRect(
        borderRadius: index == 0 ? BorderRadius.zero : BorderRadius.circular(8),
        child: InkWell(
          key: Key('memory.photo.$index'),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  PhotoViewerScreen(photos: photos, initialIndex: index),
            ),
          ),
          child: ExcludeSemantics(child: MemoryPhoto(photos[index])),
        ),
      ),
    );
    return Column(
      key: const Key('memory.photos'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(aspectRatio: 16 / 10, child: photo(0)),
        if (photos.length > 1) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: 84,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: photos.length - 1,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) => SizedBox(width: 108, child: photo(i + 1)),
            ),
          ),
        ],
      ],
    );
  }
}
