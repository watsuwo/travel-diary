import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/photo_picker.dart';

import 'package:material_ui/material_ui.dart';

import '../domain/memory_views.dart';
import '../domain/models.dart';
import '../state/app_controller.dart';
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
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                // 改札で鋏を入れた半券に、日付印を押す (docs/DESIGN.md の「形」の「切符」「日付印」)
                _StampedTicket(
                  memory: memory,
                  place: places.firstOrNull?.name,
                  number: memoryNumber(data.memories, memory),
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
                          builder: (_) => PlaceDetailScreen(placeId: place.id),
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 16),
                if (memory.photos.isNotEmpty)
                  _Photos(memory.photos)
                else
                  // 写真がなくても、写真が入る場所が分かるよう、押せる枠を置く
                  _AddPhotoFrame(onTap: addPhoto),
                // 写真があるときは、写真の下に足すボタン (ないときは、上の枠が同じ役目)
                if (memory.photos.isNotEmpty) ...[
                  const SizedBox(height: 8),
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
                if (author != null && author.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  Text(
                    l.memoryAuthor(author),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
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

/// 思い出の半券 (題名と日付) と、その右端に重ねて押した日付印 (日付と行った場所)。
class _StampedTicket extends StatelessWidget {
  const _StampedTicket({
    required this.memory,
    required this.place,
    required this.number,
  });

  final Memory memory;
  final String? place;

  /// 通し番号 (古い思い出から数える)。
  final int number;

  static const _stamp = 104.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stack(
      children: [
        // 日付印の半分ほどを切符に重ねる。題名が印の下に入りすぎないよう、右を空ける
        Padding(
          padding: const EdgeInsetsDirectional.only(end: _stamp / 2),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 140),
            child: TicketFace(
              punched: true,
              padding: const EdgeInsetsDirectional.fromSTEB(
                18,
                16,
                _stamp / 2 + 8,
                16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      TicketLabel(context.l10n.memoryTicketLabel),
                      const Spacer(),
                      TicketNumber(number),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Semantics(
                    header: true,
                    child: Text(
                      memory.title,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // 年は印だけでなく切符にも出す (印は文字を大きくしても大きくならないので)
                  TicketDate(memory.date, size: 28, withYear: true),
                ],
              ),
            ),
          ),
        ),
        // 印は飾りの形なので、文字を大きくしても印の大きさのまま (日付は切符にも出している)
        PositionedDirectional(
          end: 0,
          top: 0,
          bottom: 0,
          child: Center(
            child: MediaQuery.withNoTextScaling(
              child: DateStamp(
                key: const Key('memory.stamp'),
                date: memory.date,
                place: place,
                size: _stamp,
              ),
            ),
          ),
        ),
      ],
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
        borderRadius: BorderRadius.circular(4),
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
