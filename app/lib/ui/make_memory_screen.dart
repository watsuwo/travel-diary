import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../state/app_controller.dart';
import 'format.dart';
import 'l10n.dart';

/// 写真を選ぶ処理。テストで差し替える。
final photoPickerProvider = Provider<Future<List<String>> Function()>(
  (ref) => () async {
    final files = await ImagePicker().pickMultiImage(
      maxWidth: 2048,
      imageQuality: 85,
    );
    return [for (final f in files) f.path];
  },
);

/// 08 思い出にする。写真は自動で上げず、本人が選んだものだけを残す。
/// その日・その場所の写真を候補に出すのは、写真ライブラリの読み取りを足してから。
class MakeMemoryScreen extends ConsumerStatefulWidget {
  const MakeMemoryScreen({super.key, this.fromPlan});

  final Plan? fromPlan;

  @override
  ConsumerState<MakeMemoryScreen> createState() => _MakeMemoryScreenState();
}

class _MakeMemoryScreenState extends ConsumerState<MakeMemoryScreen> {
  late final _title = TextEditingController(text: widget.fromPlan?.title);
  final _note = TextEditingController();
  late DateTime _date =
      widget.fromPlan?.date ?? dateOnly(ref.read(clockProvider)());
  final _photos = <String>[];
  var _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    final picked = await ref.read(photoPickerProvider)();
    setState(() => _photos.addAll(picked));
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    await ref
        .read(appControllerProvider.notifier)
        .addMemory(
          title: _title.text.trim(),
          date: _date,
          fromPlan: widget.fromPlan,
          note: _note.text.trim(),
          photoSources: _photos,
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.makeMemoryTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            key: const Key('memory.title'),
            controller: _title,
            decoration: InputDecoration(labelText: l.makeMemoryTitleLabel),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.event),
            label: Text(formatDateWithYear(l, _date)),
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _date,
                firstDate: DateTime(1950),
                lastDate: ref.read(clockProvider)(),
              );
              if (picked != null) setState(() => _date = picked);
            },
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('memory.note'),
            controller: _note,
            maxLines: 4,
            decoration: InputDecoration(labelText: l.makeMemoryNoteLabel),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, path) in _photos.indexed)
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(
                        File(path),
                        width: 96,
                        height: 96,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      right: 0,
                      top: 0,
                      child: IconButton.filledTonal(
                        visualDensity: VisualDensity.compact,
                        tooltip: l.makeMemoryRemovePhoto,
                        icon: const Icon(Icons.close, size: 16),
                        onPressed: () => setState(() => _photos.removeAt(i)),
                      ),
                    ),
                  ],
                ),
              SizedBox(
                width: 96,
                height: 96,
                child: OutlinedButton(
                  key: const Key('memory.addPhotos'),
                  onPressed: _pickPhotos,
                  child: const Icon(Icons.add_photo_alternate_outlined),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l.makeMemoryPhotosHint,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            key: const Key('memory.save'),
            onPressed: _title.text.trim().isEmpty || _saving ? null : _save,
            child: Text(l.makeMemorySave),
          ),
        ),
      ),
    );
  }
}
