import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../state/app_controller.dart';
import 'confirm.dart';
import 'format.dart';
import 'memory_photo.dart';

/// 思い出の詳細。「また行きたい」で行きたい場所に戻す (UC5 振り返る)。
class MemoryDetailScreen extends ConsumerWidget {
  const MemoryDetailScreen({super.key, required this.memoryId});

  final String memoryId;

  Future<void> _again(BuildContext context, WidgetRef ref, Memory m) async {
    final controller = ref.read(appControllerProvider.notifier);
    final data = ref.read(appControllerProvider).requireValue;
    final place = data.places.where((p) => p.id == m.placeId).firstOrNull;
    if (place == null) {
      await controller.addPlace(
        name: m.title,
        tag: PlaceTag.outing,
        memo: 'また行きたい',
      );
    } else if (!place.hearts.contains(data.uid)) {
      await controller.toggleHeart(place.id);
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('「${m.title}」を行きたい場所に入れました')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final memory = data.memories.where((m) => m.id == memoryId).firstOrNull;
    if (memory == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('この思い出は削除されました')),
      );
    }
    final author = data.pair?.names[memory.createdBy];
    return Scaffold(
      appBar: AppBar(
        title: Text(memory.title),
        actions: [
          IconButton(
            tooltip: '削除',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              if (!await confirmDelete(
                context,
                '「${memory.title}」の思い出と写真を削除しますか？元に戻せません。',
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
        children: [
          if (memory.photos.isNotEmpty)
            SizedBox(
              height: 320,
              child: PageView(
                children: [
                  for (final p in memory.photos)
                    MemoryPhoto(p, fit: BoxFit.contain),
                ],
              ),
            ),
          ListTile(
            title: Text(formatDateWithYear(memory.date)),
            subtitle: author == null ? null : Text('$author が残した思い出'),
          ),
          if (memory.note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(memory.note),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.favorite_border),
              label: const Text('また行きたい'),
              onPressed: () => _again(context, ref, memory),
            ),
          ),
        ],
      ),
    );
  }
}
