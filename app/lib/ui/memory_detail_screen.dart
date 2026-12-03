import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/photo_picker.dart';

import 'package:material_ui/material_ui.dart';

import '../state/app_controller.dart';
import 'confirm.dart';
import 'format.dart';
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'memory_photo.dart';
import 'photo_viewer_screen.dart';
import 'place_detail_screen.dart';
import 'section_heading.dart';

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
        actions: [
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
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              children: [
                Text(
                  formatDateWithYear(l, memory.date),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Semantics(
                  header: true,
                  child: Text(
                    memory.title,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                  ),
                ),
                if (author != null && author.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    l.memoryAuthor(author),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (memory.photos.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  _Photos(memory.photos),
                ] else ...[
                  // 写真がなくても、写真が入る場所が分かるよう、押せる枠を置く
                  const SizedBox(height: 20),
                  _AddPhotoFrame(onTap: addPhoto),
                ],
                if (places.isNotEmpty) ...[
                  SectionHeading(l.memoryPlaceHeading),
                  Card(
                    margin: EdgeInsets.zero,
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (final (i, place) in places.indexed) ...[
                          if (i > 0) const Divider(height: 1, indent: 56),
                          ListTile(
                            key: Key('memory.place.${place.id}'),
                            leading: Icon(
                              placeTagIcon(place.tag),
                              color: scheme.primary,
                            ),
                            title: Text(place.name),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    PlaceDetailScreen(placeId: place.id),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                // 写真があるときは、いちばん下に足すボタン (ないときは、上の枠が同じ役目)
                if (memory.photos.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      key: const Key('memory.addPhoto'),
                      icon: const Icon(Icons.add_a_photo_outlined),
                      label: Text(l.memoriesAddPhotoTooltip),
                      onPressed: addPhoto,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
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
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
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
        borderRadius: BorderRadius.circular(index == 0 ? 16 : 8),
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
