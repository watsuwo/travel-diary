import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../state/app_controller.dart';
import 'confirm.dart';
import 'format.dart';
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'memory_photo.dart';
import 'place_detail_screen.dart';
import 'section_heading.dart';

/// 思い出の詳細。「また行きたい」で行きたい場所に戻す (UC5 振り返る)。右上から編集・削除する。
class MemoryDetailScreen extends ConsumerWidget {
  const MemoryDetailScreen({super.key, required this.memoryId});

  final String memoryId;

  Future<void> _again(BuildContext context, WidgetRef ref, Memory m) async {
    final controller = ref.read(appControllerProvider.notifier);
    final data = ref.read(appControllerProvider).requireValue;
    final l = context.l10n;
    final place = data.placeById(m.placeId);
    if (place == null) {
      await controller.addPlace(
        name: m.title,
        tag: PlaceTag.outing,
        memo: l.memoryAgainMemo,
      );
    } else if (!place.hearts.contains(data.uid)) {
      await controller.toggleHeart(place.id);
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.memoryAgainAdded(m.title))));
    }
  }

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
    return Scaffold(
      appBar: AppBar(
        title: Text(memory.title),
        actions: [
          IconButton(
            key: const Key('memory.edit'),
            tooltip: l.commonEditTooltip,
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => MakeMemoryScreen(editing: memory),
              ),
            ),
          ),
          IconButton(
            tooltip: l.commonDeleteTooltip,
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              if (!await confirmDelete(
                context,
                l.memoryDeleteConfirm(memory.title),
              )) {
                return;
              }
              await ref
                  .read(appControllerProvider.notifier)
                  .deleteMemory(memory.id);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          if (memory.photos.isNotEmpty) _Photos(memory.photos),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  formatDateWithYear(l, memory.date),
                  style: theme.textTheme.titleLarge,
                ),
                if (author != null)
                  Text(
                    l.memoryAuthor(author),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (data.placeById(memory.placeId) case final place?) ...[
                  SectionHeading(l.memoryPlaceHeading),
                  Card(
                    child: ListTile(
                      leading: Icon(
                        placeTagIcon(place.tag),
                        color: theme.colorScheme.primary,
                      ),
                      title: Text(place.name),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PlaceDetailScreen(placeId: place.id),
                        ),
                      ),
                    ),
                  ),
                ],
                if (memory.note.isNotEmpty) ...[
                  SectionHeading(l.memoryNoteHeading),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        memory.note,
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  icon: const Icon(Icons.favorite_border),
                  label: Text(l.memoryAgain),
                  onPressed: () => _again(context, ref, memory),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 写真。横にめくり、右上に何枚目か、下に点を出す (何枚あるか分かるように)。
class _Photos extends StatefulWidget {
  const _Photos(this.photos);

  final List<String> photos;

  @override
  State<_Photos> createState() => _PhotosState();
}

class _PhotosState extends State<_Photos> {
  var _index = 0;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final count = widget.photos.length;
    return Column(
      children: [
        SizedBox(
          height: 360,
          child: Stack(
            children: [
              Positioned.fill(
                child: ColoredBox(
                  color: scheme.surfaceContainerHigh,
                  child: PageView(
                    key: const Key('memory.photos'),
                    onPageChanged: (i) => setState(() => _index = i),
                    children: [
                      for (final (i, p) in widget.photos.indexed)
                        Semantics(
                          image: true,
                          label: l.memoryPhotoLabel(i + 1, count),
                          child: MemoryPhoto(p, fit: BoxFit.contain),
                        ),
                    ],
                  ),
                ),
              ),
              if (count > 1)
                Positioned(
                  top: 12,
                  right: 12,
                  child: ExcludeSemantics(
                    child: Container(
                      key: const Key('memory.photoCounter'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        l.memoryPhotoCounter(_index + 1, count),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (count > 1)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < count; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == _index ? 16 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: i == _index
                            ? scheme.primary
                            : scheme.outlineVariant,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
