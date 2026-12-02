import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../data/photo_library.dart';
import '../domain/models.dart';
import '../domain/photo_candidates.dart';
import '../state/app_controller.dart';
import 'confirm.dart';
import 'diary_calendar.dart';
import 'format.dart';
import 'l10n.dart';
import 'save_action.dart';
import 'memory_photo.dart';
import 'place_field.dart';
import 'section_heading.dart';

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
/// 予定から思い出にするときは、その日の写真を候補に並べる (iOS だけ。docs/DESIGN.md の「08 思い出にする: その日の写真の候補」)。
/// [editing] を渡すと思い出の編集になり、名前・日・行った場所・ひとこと日記だけを直す (写真は変えない)。
/// 書きかけで閉じようとしたら、閉じてよいか聞く。
class MakeMemoryScreen extends ConsumerStatefulWidget {
  const MakeMemoryScreen({super.key, this.fromPlan, this.editing});

  final Plan? fromPlan;
  final Memory? editing;

  @override
  ConsumerState<MakeMemoryScreen> createState() => _MakeMemoryScreenState();
}

class _MakeMemoryScreenState extends ConsumerState<MakeMemoryScreen> {
  late final _initialTitle =
      widget.editing?.title ?? widget.fromPlan?.title ?? '';
  late final _initialDate =
      widget.editing?.date ??
      widget.fromPlan?.date ??
      dateOnly(ref.read(clockProvider)());
  late final _initialPlaceIds =
      widget.editing?.placeIds ?? [...?widget.fromPlan?.placeIds];
  late final _title = TextEditingController(text: _initialTitle);
  late DateTime _date = _initialDate;
  late List<String> _placeIds = [..._initialPlaceIds];
  final _photos = <String>[];

  /// 編集のとき、残している今の写真 (外すと減る)。
  late final _kept = [...?widget.editing?.photos];
  var _saving = false;

  /// その日の写真の候補。まだ見ていなければ null。
  List<PhotoCandidate>? _candidates;
  var _loadingCandidates = false;
  var _denied = false;
  int _candidateRequest = 0;
  Future<PhotoAccess>? _requestingAccess;
  final _chosen = <String>{};
  final _thumbs = <String, Future<Uint8List?>>{};

  PhotoLibrary get _library => ref.read(photoLibraryProvider);
  bool get _showCandidates =>
      widget.editing == null && widget.fromPlan != null && _library.supported;

  /// 入れたものがあるか (あれば、閉じる前に聞く)。
  bool get _dirty =>
      !_saving &&
      (_title.text.trim() != _initialTitle.trim() ||
          _date != _initialDate ||
          !listEquals(_placeIds, _initialPlaceIds) ||
          _photos.isNotEmpty ||
          _kept.length != (widget.editing?.photos.length ?? 0) ||
          _chosen.isNotEmpty);

  Future<void> _loadCandidates() async {
    final request = ++_candidateRequest;
    final day = _date;
    final library = _library;
    setState(() => _loadingCandidates = true);
    try {
      final access = await (_requestingAccess ??= library.requestAccess());
      if (!mounted || request != _candidateRequest) return;
      _requestingAccess = null;
      if (access == PhotoAccess.denied) {
        setState(() => _denied = true);
        return;
      }
      final photos = await library.photosOn(day);
      if (!mounted || request != _candidateRequest) return;
      final plan = widget.fromPlan!;
      final place = ref
          .read(appControllerProvider)
          .value
          ?.placeById(plan.firstPlaceId);
      setState(
        () => _candidates = rankCandidates(
          photos,
          near: plan.locationWith(place),
        ),
      );
    } finally {
      if (mounted && request == _candidateRequest) {
        _requestingAccess = null;
        setState(() => _loadingCandidates = false);
      }
    }
  }

  void _changeDate(DateTime day) {
    if (day == _date) return;
    final reload = _loadingCandidates || _candidates != null;
    setState(() {
      _date = day;
      _candidates = null;
      _candidateRequest++;
      _loadingCandidates = false;
    });
    if (reload) _loadCandidates();
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    final picked = await ref.read(photoPickerProvider)();
    setState(() => _photos.addAll(picked));
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final controller = ref.read(appControllerProvider.notifier);
    // 写真をアプリのフォルダに写すところで失敗し得る (空きがない・もとの写真が消えたなど)
    final saved = await trySave(context, () async {
      if (widget.editing case final memory?) {
        await controller.updateMemory(
          memory,
          title: _title.text.trim(),
          date: _date,
          placeIds: _placeIds,
          keepPhotos: _kept,
          addPhotoSources: _photos,
        );
        return;
      }
      // 選んだ候補だけをファイルにして残す (選ばなかった写真は読まない・送らない)
      final chosen = <String>[
        for (final id in _chosen.toList()) ?await _library.filePath(id),
      ];
      await controller.addMemory(
        title: _title.text.trim(),
        date: _date,
        fromPlan: widget.fromPlan,
        placeIds: _placeIds,
        photoSources: [...chosen, ..._photos],
      );
    });
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop();
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final editing = widget.editing != null;
    return DiscardGuard(
      dirty: _dirty,
      child: Scaffold(
        appBar: AppBar(
          title: Text(editing ? l.memoryEditTitle : l.makeMemoryTitle),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            TextField(
              key: const Key('memory.title'),
              controller: _title,
              style: Theme.of(context).textTheme.titleMedium,
              decoration: InputDecoration(
                labelText: l.makeMemoryTitleLabel,
                prefixIcon: const Icon(Icons.bookmark_border),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            // 日付は、入力欄と同じ形の欄を押して選ぶ
            InkWell(
              borderRadius: BorderRadius.circular(14),
              key: const Key('memory.date'),
              onTap: () async {
                final today = ref.read(clockProvider)();
                final picked = await pickDiaryDate(
                  context,
                  today: today,
                  initial: _date,
                  first: DateTime(1950),
                  last: today,
                );
                if (picked != null && mounted) _changeDate(picked);
              },
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: l.planDateLabel,
                  prefixIcon: const Icon(Icons.event),
                  suffixIcon: const Icon(Icons.expand_more),
                ),
                child: Text(
                  formatDateWithYear(l, _date),
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            ),
            const SizedBox(height: 12),
            // 行きたい場所から選ぶと、思い出の地図に出る
            PlacesField(
              fromMap: true,
              label: l.memoryPlaceLabel,
              value: _placeIds,
              onChanged: (ids) => setState(() => _placeIds = ids),
            ),
            if (_showCandidates) ...[
              SectionHeading(l.diaryDatePhotosOn(formatDate(l, _date))),
              _candidateSection(context),
            ],
            ...[
              SectionHeading(l.makeMemoryPhotosHeading),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (i, path) in _kept.indexed)
                    Stack(
                      key: Key('memory.keptPhoto.$i'),
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: SizedBox(
                            width: 96,
                            height: 96,
                            child: MemoryPhoto(path),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          top: 0,
                          child: IconButton.filledTonal(
                            visualDensity: VisualDensity.compact,
                            tooltip: l.makeMemoryRemovePhoto,
                            icon: const Icon(Icons.close, size: 16),
                            onPressed: () => setState(() => _kept.removeAt(i)),
                          ),
                        ),
                      ],
                    ),
                  for (final id in _chosen)
                    Stack(
                      key: Key('memory.chosen.$id'),
                      children: [
                        _thumbnail(id),
                        Positioned(
                          right: 0,
                          top: 0,
                          child: IconButton.filledTonal(
                            tooltip: l.makeMemoryRemovePhoto,
                            icon: const Icon(Icons.close, size: 16),
                            onPressed: () => _toggle(id),
                          ),
                        ),
                      ],
                    ),
                  for (final (i, path) in _photos.indexed)
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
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
                            onPressed: () =>
                                setState(() => _photos.removeAt(i)),
                          ),
                        ),
                      ],
                    ),
                  // 写真がまだなければ横いっぱいに「写真を選ぶ」と書き、あれば並びの最後に小さく置く
                  SizedBox(
                    width: _kept.isEmpty && _photos.isEmpty && _chosen.isEmpty
                        ? double.infinity
                        : 96,
                    height: 96,
                    child: Tooltip(
                      message: _candidates == null
                          ? l.makeMemoryPickPhotos
                          : l.makeMemoryPickOtherPhotos,
                      child: OutlinedButton(
                        key: const Key('memory.addPhotos'),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Theme.of(context)
                              .colorScheme
                              .surfaceContainerLowest,
                          side: BorderSide(
                            color: Theme.of(context).colorScheme.outlineVariant,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _pickPhotos,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.add_a_photo_outlined),
                            const SizedBox(height: 6),
                            Text(
                              _kept.isEmpty &&
                                      _photos.isEmpty &&
                                      _chosen.isEmpty
                                  ? l.makeMemoryPickPhotos
                                  : l.makeMemoryAddMore,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                l.makeMemoryPhotosHint,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(
              key: const Key('memory.save'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: _title.text.trim().isEmpty || _saving ? null : _save,
              child: Text(editing ? l.commonSave : l.makeMemorySave),
            ),
          ),
        ),
      ),
    );
  }

  Widget _candidateSection(BuildContext context) {
    final l = context.l10n;
    final candidates = _candidates;
    if (_denied) {
      return Row(
        children: [
          Expanded(child: Text(l.makeMemoryCandidatesDenied)),
          TextButton(
            key: const Key('memory.candidates.settings'),
            onPressed: _library.openSettings,
            child: Text(l.makeMemoryCandidatesOpenSettings),
          ),
        ],
      );
    }
    if (candidates == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          key: const Key('memory.candidates.show'),
          icon: _loadingCandidates
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.photo_library_outlined),
          label: Text(l.makeMemoryCandidatesShow),
          onPressed: _loadingCandidates ? null : _loadCandidates,
        ),
      );
    }
    if (candidates.isEmpty) {
      return Text(
        l.makeMemoryCandidatesEmpty,
        key: const Key('memory.candidates.empty'),
      );
    }
    // 押した写真は、下の「残す写真」に移る (候補には残さない。同じ写真を 2 か所に出さない)
    final scheme = Theme.of(context).colorScheme;
    final shelf = [
      for (final c in candidates)
        if (!_chosen.contains(c.id)) c,
    ];
    if (shelf.isEmpty) {
      return Text(
        l.makeMemoryCandidatesAllChosen,
        key: const Key('memory.candidates.allChosen'),
      );
    }
    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: shelf.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final c = shelf[i];
          return Semantics(
            label: l.makeMemoryCandidateLabel(i + 1),
            button: true,
            excludeSemantics: true,
            onTap: () => _toggle(c.id),
            child: InkWell(
              key: Key('memory.candidate.${c.id}'),
              borderRadius: BorderRadius.circular(8),
              onTap: () => _toggle(c.id),
              child: Stack(
                children: [
                  _thumbnail(c.id),
                  // 押すと残す写真に入ると分かる「+」
                  Positioned(
                    right: 4,
                    top: 4,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.add_circle,
                        color: scheme.primary,
                        size: 24,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _thumbnail(String id) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: SizedBox.square(
      dimension: 96,
      child: FutureBuilder(
        future: _thumbs[id] ??= _library.thumbnail(id),
        builder: (context, snap) => switch (snap.data) {
          final Uint8List bytes => Image.memory(bytes, fit: BoxFit.cover),
          _ => ColoredBox(
            color: Theme.of(context).colorScheme.surfaceContainerHigh,
          ),
        },
      ),
    ),
  );

  void _toggle(String id) => setState(
    () => _chosen.contains(id) ? _chosen.remove(id) : _chosen.add(id),
  );
}
