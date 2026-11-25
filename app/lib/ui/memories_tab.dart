import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../state/app_controller.dart';
import 'format.dart';
import 'make_memory_screen.dart';
import 'memory_detail_screen.dart';
import 'memory_photo.dart';

/// 09 思い出。新しい順のタイムライン。月ごとに見出しを付ける。
/// アルバム・思い出マップの切り替えはあとで足す。
class MemoriesTab extends ConsumerWidget {
  const MemoriesTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final memories = [...data.memories]
      ..sort((a, b) => b.date.compareTo(a.date));

    final children = <Widget>[];
    DateTime? month;
    for (final m in memories) {
      final mMonth = DateTime(m.date.year, m.date.month);
      if (mMonth != month) {
        month = mMonth;
        children.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(
              formatMonth(mMonth),
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        );
      }
      children.add(_MemoryCard(memory: m));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('思い出')),
      floatingActionButton: FloatingActionButton(
        key: const Key('memories.add'),
        heroTag: 'memories.add',
        tooltip: '思い出を追加',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const MakeMemoryScreen()),
        ),
        child: const Icon(Icons.add),
      ),
      body: memories.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  '思い出はまだありません。\nおでかけした翌日に「思い出にする？」から残せます。',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 88),
              children: children,
            ),
    );
  }
}

class _MemoryCard extends StatelessWidget {
  const _MemoryCard({required this.memory});

  final Memory memory;

  @override
  Widget build(BuildContext context) {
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
                child: MemoryPhoto(memory.photos.first),
              ),
            ListTile(
              title: Text(memory.title),
              subtitle: Text(
                [
                  formatDate(memory.date),
                  if (memory.photos.length > 1) '写真${memory.photos.length}枚',
                  if (memory.note.isNotEmpty) memory.note,
                ].join('・'),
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
