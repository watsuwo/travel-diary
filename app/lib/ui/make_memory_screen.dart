import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/nearby_places.dart';
import '../data/photo_library.dart';
import '../domain/ids.dart';
import '../domain/models.dart';
import '../domain/photo_candidates.dart';
import '../domain/planning.dart';
import '../state/app_controller.dart';
import 'app_mark.dart';
import 'confirm.dart';
import 'diary_calendar.dart';
import 'format.dart';
import 'l10n.dart';
import 'memory_photo_actions.dart';
import 'pick_field.dart';
import 'place_field.dart';
import 'save_action.dart';
import 'section_heading.dart';
import 'theme.dart';

/// 08 思い出にする。写真は自動で上げず、本人が選んだものだけを残す。
/// 予定から思い出にするときは、その日の写真を候補に並べる (iOS だけ。docs/DESIGN.md の「08 思い出にする: その日の写真の候補」)。
/// [editing] を渡すと思い出の編集になり、名前・日付・行った場所だけを直す。写真は思い出の詳細で足し・消す
/// (2026-12-16。前は編集でも写真を外せ、消し方が詳細と 2 通りあった)。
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

  /// 最後の日。予定から作るなら予定の最後の日 (旅行の途中で作るなら今日まで)。
  late final _initialEnd = () {
    if (widget.editing case final m?) return m.lastDay;
    final today = dateOnly(ref.read(clockProvider)());
    final end = widget.fromPlan?.lastDay ?? _initialDate;
    if (end.isAfter(today) && !_initialDate.isAfter(today)) return today;
    return end;
  }();
  late final _initialPlaceIds =
      widget.editing?.placeIds ?? [...?widget.fromPlan?.placeIds];
  late final _title = TextEditingController(text: _initialTitle);
  late DateTime _date = _initialDate;
  late DateTime _end = _initialEnd;
  late List<String> _placeIds = [..._initialPlaceIds];
  final _photos = <String>[];
  var _saving = false;

  /// その日の写真の候補。まだ見ていなければ null。
  List<PhotoCandidate>? _candidates;
  var _loadingCandidates = false;
  var _denied = false;
  int _candidateRequest = 0;
  Future<PhotoAccess>? _requestingAccess;
  final _chosen = <String>{};

  /// 写真を撮った近くの、行きたい場所にない施設 (押すと行きたい場所にも入る)。写真を読んだあとに探す。
  List<NearbyPlace> _newNearby = const [];

  /// 地図や近くの施設から足し、まだ保存していない場所 (ID から)。
  final _drafts = <String, Place>{};
  final _thumbs = <String, Future<Uint8List?>>{};

  PhotoLibrary get _library => ref.read(photoLibraryProvider);
  bool get _showCandidates =>
      widget.editing == null && widget.fromPlan != null && _library.supported;

  /// 入れたものがあるか (あれば、閉じる前に聞く)。
  bool get _dirty =>
      !_saving &&
      (_title.text.trim() != _initialTitle.trim() ||
          _date != _initialDate ||
          _end != _initialEnd ||
          !listEquals(_placeIds, _initialPlaceIds) ||
          _photos.isNotEmpty ||
          _chosen.isNotEmpty);

  /// 写真の候補を探す日 (思い出の初日から最後の日まで)。
  List<DateTime> get _candidateDays => [
    for (var i = 0; i < planDayCount(_date, _end); i++)
      DateTime(_date.year, _date.month, _date.day + i),
  ];

  Future<void> _loadCandidates() async {
    final request = ++_candidateRequest;
    final days = _candidateDays;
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
      final photos = [for (final day in days) ...await library.photosOn(day)];
      if (!mounted || request != _candidateRequest) return;
      final plan = widget.fromPlan!;
      final place = ref
          .read(appControllerProvider)
          .value
          ?.placeById(plan.firstPlaceId);
      setState(
        () => _candidates = rankCandidates(photos, near: place?.location),
      );
      unawaited(_findNewNearby(photos, request));
    } finally {
      if (mounted && request == _candidateRequest) {
        _requestingAccess = null;
        setState(() => _loadingCandidates = false);
      }
    }
  }

  void _changeDates(DateTime day, DateTime end) {
    if (day == _date && end == _end) return;
    final reload = _loadingCandidates || _candidates != null;
    setState(() {
      _date = day;
      _end = end;
      _candidates = null;
      _newNearby = const [];
      _candidateRequest++;
      _loadingCandidates = false;
    });
    if (reload) _loadCandidates();
  }

  /// 写真の候補の見出しに出す日付。1 日なら「12月27日(日)」、何日もなら「12月27日(日)〜12月29日(火)」。
  String _datesLabel(AppLocalizations l) => _end == _date
      ? formatDate(l, _date)
      : l.planDateRange(formatDate(l, _date), formatDate(l, _end));

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  /// いま思い出に入る写真の枚数 (候補から選んだ・足した)。[maxMemoryPhotos] まで。
  int get _photoCount => _chosen.length + _photos.length;

  /// 写真を選んで縮めているあいだ (選ぶ画面が閉じてから、写真が並ぶまで)。並びの最後に回る丸の枠を出す。
  var _picking = false;

  Future<void> _pickPhotos() async {
    setState(() => _picking = true);
    try {
      final picked = await pickMemoryPhotos(context, ref, current: _photoCount);
      if (!mounted) return;
      setState(() => _photos.addAll(picked));
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final controller = ref.read(appControllerProvider.notifier);
    // 写真をアプリのフォルダに写すところで失敗し得る (空きがない・もとの写真が消えたなど)
    final saved = await trySave(context, () async {
      // 地図や近くの施設から足した場所は、ここで行きたい場所に入れる (外したものは入れない)
      for (final id in _placeIds) {
        if (_drafts[id] case final p?) {
          await controller.addPlace(
            id: p.id,
            name: p.name,
            tag: p.tag,
            address: p.address,
            location: p.location,
          );
          _drafts.remove(id);
        }
      }
      if (widget.editing case final memory?) {
        await controller.updateMemory(
          memory,
          title: _title.text.trim(),
          date: _date,
          endDate: _end,
          placeIds: _placeIds,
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
        endDate: _end,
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
        appBar: WaveAppBar(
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
            // 日付は、入力欄と同じ形の欄を押して選ぶ。予定と同じく、初日と最後の日を選べる (2 回目に押した日が最後の日)
            PickField(
              key: const Key('memory.date'),
              labelText: l.planDateLabel,
              icon: Icons.event,
              value: _end == _date
                  ? formatDateWithYear(l, _date)
                  : l.planDateRange(
                      formatDateWithYear(l, _date),
                      formatDate(l, _end),
                    ),
              placeholder: '',
              onTap: () async {
                final today = ref.read(clockProvider)();
                final picked = await pickPlanDates(
                  context,
                  today: today,
                  initial: _date,
                  initialEnd: _end,
                  first: DateTime(1950),
                  last: _end.isAfter(today) ? _end : today,
                );
                if (picked case (final start, final end)? when mounted) {
                  _changeDates(dateOnly(start), dateOnly(end));
                }
              },
            ),
            const SizedBox(height: 12),
            // 行きたい場所から選ぶと、思い出の地図に出る
            PlacesField(
              onAddFromMap: (name, location) =>
                  _draft(name: name, location: location),
              drafts: _drafts,
              label: l.memoryPlaceLabel,
              value: _placeIds,
              onChanged: (ids) => setState(() => _placeIds = ids),
            ),
            if (_showCandidates) ...[
              SectionHeading(l.diaryDatePhotosOn(_datesLabel(l))),
              _candidateSection(context),
              _nearbyPlaces(context),
            ],
            // 写真は作るときだけ選ぶ。編集では変えない (詳細でする)
            if (!editing) ...[
              SectionHeading(l.makeMemoryPhotosHeading),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final id in _chosen)
                    _RemovablePhoto(
                      key: Key('memory.chosen.$id'),
                      onRemove: () => _toggle(id),
                      child: _thumbnail(id),
                    ),
                  for (final (i, path) in _photos.indexed)
                    _RemovablePhoto(
                      onRemove: () => setState(() => _photos.removeAt(i)),
                      child: Image.file(File(path), fit: BoxFit.cover),
                    ),
                  if (_picking)
                    Semantics(
                      label: l.memoryPhotosImporting,
                      liveRegion: true,
                      child: Container(
                        key: const Key('memory.photosImporting'),
                        width: 96,
                        height: 96,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(AppTheme.radius),
                        ),
                        child: const SizedBox.square(
                          dimension: 24,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        ),
                      ),
                    ),
                  // 写真がまだなければ横いっぱいに「写真を選ぶ」と書き、あれば並びの最後に小さく置く
                  SizedBox(
                    width: _photos.isEmpty && _chosen.isEmpty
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
                              .surfaceContainerLow,
                          side: BorderSide(
                            color: Theme.of(context).colorScheme.outlineVariant,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppTheme.radius,
                            ),
                          ),
                        ),
                        onPressed: _picking ? null : _pickPhotos,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.add_a_photo_outlined),
                            const SizedBox(height: 6),
                            Text(
                              _photos.isEmpty && _chosen.isEmpty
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
            child: FormSaveButton(
              key: const Key('memory.save'),
              label: editing ? l.commonSave : l.makeMemorySave,
              onPressed: _title.text.trim().isEmpty || _saving ? null : _save,
            ),
          ),
        ),
      ),
    );
  }

  /// 行きたい場所から離れたところで撮った写真の近くの施設を探す (枚数の多い場所から 3 か所、それぞれ近い順に 2 つ、全部で 4 つまで)。
  /// 1 つだけだと、近くの催しの名前 (「鎌倉まつり」) などが先に出て、行った施設が出ないことがあるため。
  /// 同じ名前の場所がもう保存してあれば出さない (保存した場所は、位置で候補に出す)。
  Future<void> _findNewNearby(List<PhotoCandidate> photos, int request) async {
    final places =
        ref.read(appControllerProvider).value?.places ?? const <Place>[];
    final search = ref.read(nearbyPlaceSearchProvider);
    final found = <NearbyPlace>[];
    for (final spot in unsavedPhotoSpots(photos, places)) {
      final near = await search(spot.center);
      if (!mounted || request != _candidateRequest) return;
      found.addAll(
        near
            .where(
              (n) =>
                  findSamePlace(places, name: n.name) == null &&
                  !found.any((f) => f.name == n.name),
            )
            .take(2),
      );
      if (found.length >= 4) break;
    }
    if (found.isNotEmpty) setState(() => _newNearby = found.take(4).toList());
  }

  /// 行きたい場所にない施設を、行った場所に入れる (地図から選ぶときと同じく、保存するときに行きたい場所にも入る)。
  void _addNewNearby(NearbyPlace n) {
    setState(() {
      _newNearby = [..._newNearby.where((x) => x != n)];
      final id = _draft(
        name: n.name,
        tag: n.tag,
        address: n.address,
        location: n.location,
      );
      _placeIds = [..._placeIds, id];
    });
  }

  /// まだ保存しない場所を作り、その ID を返す。思い出を保存するときに、行った場所に残っているものだけを
  /// 行きたい場所に入れる (やめたら何も残らない・相手に通知しない)。
  String _draft({
    required String name,
    required PlaceLocation location,
    PlaceTag? tag,
    String address = '',
  }) {
    final now = ref.read(clockProvider)();
    final place = Place(
      id: newId(),
      name: name,
      tag: tag,
      addedBy: ref.read(appControllerProvider).requireValue.uid,
      createdAt: now,
      updatedAt: now,
      address: address,
      location: location,
    );
    _drafts[place.id] = place;
    return place.id;
  }

  /// 写真を撮った近くにある行きたい場所 (行った場所の候補)。押すと行った場所に入り、札は消える。
  /// 候補の写真を読んでから出す。近くの場所がなければ何も出さない (docs/DESIGN.md「08 思い出にする: 写真の場所から行った場所の候補」)。
  Widget _nearbyPlaces(BuildContext context) {
    final candidates = _candidates;
    if (candidates == null || candidates.isEmpty) {
      return const SizedBox.shrink();
    }
    final places = ref.watch(appControllerProvider).value?.places ?? const [];
    final nearby = placesNearPhotos(
      candidates,
      places,
      exclude: _placeIds.toSet(),
    );
    if (nearby.isEmpty && _newNearby.isEmpty) return const SizedBox.shrink();
    final l = context.l10n;
    final theme = Theme.of(context);
    return Padding(
      key: const Key('memory.nearby'),
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l.makeMemoryNearbyHeading,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final p in nearby)
                Semantics(
                  label: l.makeMemoryNearbyAdd(p.name),
                  button: true,
                  excludeSemantics: true,
                  child: ActionChip(
                    key: Key('memory.nearby.${p.id}'),
                    avatar: const Icon(Icons.add, size: 18),
                    label: Text(p.name),
                    onPressed: () =>
                        setState(() => _placeIds = [..._placeIds, p.id]),
                  ),
                ),
              // 行きたい場所にない施設は、ピンに＋の印で見分ける (押すと行きたい場所にも入る)
              for (final (i, n) in _newNearby.indexed)
                Semantics(
                  label: l.makeMemoryNearbyAddNew(n.name),
                  button: true,
                  excludeSemantics: true,
                  child: ActionChip(
                    key: Key('memory.nearbyNew.$i'),
                    avatar: const Icon(
                      Icons.add_location_alt_outlined,
                      size: 18,
                    ),
                    label: Text(n.name),
                    onPressed: () => _addNewNearby(n),
                  ),
                ),
            ],
          ),
        ],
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
          // 押すと残す写真に入る。選ぶ前に確かめたいときは、左下の虫めがね (か長押し) で大きく開く
          return Semantics(
            label: l.makeMemoryCandidateLabel(i + 1),
            button: true,
            excludeSemantics: true,
            onTap: () => _toggle(c.id),
            customSemanticsActions: {
              CustomSemanticsAction(label: l.makeMemoryPreviewTooltip): () =>
                  _preview(c.id),
            },
            child: InkWell(
              key: Key('memory.candidate.${c.id}'),
              borderRadius: BorderRadius.circular(4),
              onTap: () => _toggle(c.id),
              onLongPress: () => _preview(c.id),
              child: Stack(
                children: [
                  _thumbnail(c.id),
                  Positioned(
                    left: 0,
                    bottom: 0,
                    child: IconButton(
                      key: Key('memory.preview.${c.id}'),
                      tooltip: l.makeMemoryPreviewTooltip,
                      onPressed: () => _preview(c.id),
                      style: _photoButtonStyle(Alignment.bottomLeft),
                      icon: const _PhotoBadge(Icons.zoom_in),
                    ),
                  ),
                  const Positioned(
                    right: 5,
                    top: 5,
                    child: _PhotoBadge(Icons.add),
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
    borderRadius: BorderRadius.circular(4),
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

  /// 候補の写真を大きく開く。「残す写真に追加」で、押したときと同じく残す写真に入れる。
  Future<void> _preview(String id) async {
    final l = context.l10n;
    final add = await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: FutureBuilder(
                future: _library.filePath(id),
                builder: (context, snap) => switch (snap.data) {
                  final String path => Image.file(
                    File(path),
                    key: const Key('memory.preview.image'),
                    fit: BoxFit.contain,
                    cacheWidth: 1600,
                  ),
                  // 取り出すまでは、候補の小さい画像を広げて出す
                  _ => FutureBuilder(
                    future: _thumbs[id] ??= _library.thumbnail(id),
                    builder: (context, t) => switch (t.data) {
                      final Uint8List bytes => Image.memory(
                        bytes,
                        fit: BoxFit.contain,
                      ),
                      _ => const SizedBox(
                        height: 240,
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    },
                  ),
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: Text(l.commonCloseTooltip),
                  ),
                  FilledButton(
                    key: const Key('memory.preview.add'),
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(l.makeMemoryPreviewAdd),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (add == true && mounted && !_chosen.contains(id)) _toggle(id);
  }

  void _toggle(String id) {
    if (!_chosen.contains(id) && _photoCount >= maxMemoryPhotos) {
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(context.l10n.memoryPhotosFull(maxMemoryPhotos)),
          ),
        );
      return;
    }
    setState(() => _chosen.contains(id) ? _chosen.remove(id) : _chosen.add(id));
  }
}

/// 残す写真の 1 枚 (96 の四角)。右上の「×」で外す。
class _RemovablePhoto extends StatelessWidget {
  const _RemovablePhoto({
    super.key,
    required this.onRemove,
    required this.child,
  });

  final VoidCallback onRemove;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox.square(dimension: 96, child: child),
        ),
        Positioned(
          right: 0,
          top: 0,
          child: IconButton(
            tooltip: context.l10n.makeMemoryRemovePhoto,
            style: _photoButtonStyle(Alignment.topRight),
            icon: const _PhotoBadge(Icons.close),
            onPressed: onRemove,
          ),
        ),
      ],
    );
  }
}

// 写真を覆う面は小さくし、操作できる領域は48のまま隅に寄せる。
ButtonStyle _photoButtonStyle(Alignment alignment) => IconButton.styleFrom(
  fixedSize: const Size.square(48),
  padding: const EdgeInsets.all(5),
  alignment: alignment,
);

class _PhotoBadge extends StatelessWidget {
  const _PhotoBadge(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final add = icon == Icons.add;
    final ink = add ? colors.onSecondaryContainer : colors.onSurface;
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: add ? colors.secondaryContainer : colors.surfaceContainerLow,
        border: Border.all(color: ink.withValues(alpha: .55)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, color: ink, size: 18),
    );
  }
}
