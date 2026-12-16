import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/planning.dart';
import '../state/app_controller.dart';
import '../state/place_visits.dart';
import 'field_label.dart';
import 'icon_tile.dart';
import 'place_row.dart' show PlaceTagBadge, PlaceTagTile, placeStatusText;
import 'l10n.dart';
import 'text_input_dialog.dart';
import 'map_pick_screen.dart';

/// 行きたい場所から、いくつでも選ぶ欄 (選ばなくてもよい)。予定の「行きたい場所」と思い出の「行った場所」で使う。
/// 選んだ場所は札で並べ、「場所を追加」で選ぶシートを開く (チェックを付けて、まとめて選ぶ)。
/// [onAddFromMap] があれば、シートのいちばん上に「地図から選ぶ」を置き、一覧にない場所を地図にピンを立てて足せる
/// (思い出の「行った場所」)。足した場所はまだ保存せず、[onAddFromMap] が返す ID で札に出す。行きたい場所に
/// 入れるのは、思い出を保存したとき (2026-12-16。前はその場で保存し、思い出をやめても場所が残って相手に通知していた)。
class PlacesField extends ConsumerWidget {
  const PlacesField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.keyPrefix = 'memory',
    this.onAddFromMap,
    this.drafts = const {},
  });

  final String label;

  /// 選んでいる場所の id (選んだ順)。
  final List<String> value;
  final ValueChanged<List<String>> onChanged;

  /// テスト用のキーの頭 (`{keyPrefix}.place`・`{keyPrefix}.placeChip.{id}`)。
  final String keyPrefix;

  /// 地図で足した場所 (名前と位置) を受け取り、札に使う ID を返す。
  final String Function(String name, PlaceLocation location)? onAddFromMap;

  /// まだ保存していない、地図などで足した場所 (ID から)。札の名前に使う。
  final Map<String, Place> drafts;

  bool get fromMap => onAddFromMap != null;

  Future<void> _pick(BuildContext context, WidgetRef ref) async {
    final result = await showModalBottomSheet<_PickResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _PlacePickSheet(selected: value, fromMap: fromMap),
    );
    if (result == null || !context.mounted) return;
    // まだ保存していない場所はシートに出ないので、選んだままにする (外すのは札の ×)
    final kept = [
      for (final id in value)
        if (drafts.containsKey(id)) id,
    ];
    switch (result) {
      case _Picked(:final ids):
        onChanged([...ids, ...kept]);
      case _FromMap(:final ids):
        final added = await _addFromMap(context, ref);
        onChanged([...ids, ...kept, ?added]);
    }
  }

  /// 地図でピンを立て、名前を付けて足す。足した場所の id (やめたら null)。
  Future<String?> _addFromMap(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final at = await pickLocationOnMap(
      context,
      name: l.savePlaceLocationThisPlace,
    );
    final location = at?.location;
    if (location == null || !context.mounted) return null;
    final name = await showTextInputDialog(
      context,
      title: l.memoryPlaceNameTitle,
      label: l.savePlaceNameLabel,
      fieldKey: const Key('place.map.name'),
      submitKey: const Key('place.map.submit'),
    );
    if (name == null || name.trim().isEmpty) return null;
    return onAddFromMap!(name.trim(), location);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final l = context.l10n;
    // 消された場所は、選んでいないことにする
    final selected = [
      for (final id in value) ?(data.placeById(id) ?? drafts[id]),
    ];
    return InputDecorator(
      decoration: InputDecoration(
        label: optionalLabel(context, label),
        prefixIcon: const Icon(Icons.place_outlined),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final p in selected)
            InputChip(
              key: Key('$keyPrefix.placeChip.${p.id}'),
              avatar: Icon(placeTagIcon(p.tag), size: 18),
              label: Text(p.name),
              deleteIcon: const Icon(Icons.close, size: 18),
              deleteButtonTooltipMessage: l.makeMemoryRemovePhoto,
              onDeleted: () => onChanged([
                for (final id in value)
                  if (id != p.id) id,
              ]),
            ),
          ActionChip(
            key: Key('$keyPrefix.place'),
            avatar: const Icon(Icons.add, size: 18),
            label: Text(l.memoryPlaceAdd),
            onPressed: () => _pick(context, ref),
          ),
        ],
      ),
    );
  }
}

/// 選ぶシートの結果: 選んだ場所 (選んだ順)、または「地図から選ぶ」(それまでに選んだ場所を持っていく)。
sealed class _PickResult {
  const _PickResult(this.ids);
  final List<String> ids;
}

class _Picked extends _PickResult {
  const _Picked(super.ids);
}

class _FromMap extends _PickResult {
  const _FromMap(super.ids);
}

/// 行きたい場所を選ぶ下からのシート。上に見出しと ×、名前の絞り込み (場所が多いとき)、
/// 区切りの線で並べた行 (太い名前、その下にタグ・状態、右にチェック)、下に決定のボタン。
class _PlacePickSheet extends ConsumerStatefulWidget {
  const _PlacePickSheet({required this.selected, required this.fromMap});

  final List<String> selected;
  final bool fromMap;

  @override
  ConsumerState<_PlacePickSheet> createState() => _PlacePickSheetState();
}

class _PlacePickSheetState extends ConsumerState<_PlacePickSheet> {
  late final List<String> _ids = [...widget.selected];
  var _query = '';

  /// 絞り込みの欄を出す場所の数。
  static const _searchFrom = 8;

  void _toggle(String id) =>
      setState(() => _ids.contains(id) ? _ids.remove(id) : _ids.add(id));

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appControllerProvider).requireValue;
    final today = ref.watch(clockProvider)();
    final visits = watchPlaceVisits(ref);
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final all = rankPlaces(data.places);
    final q = _query.trim().toLowerCase();
    final shown = [
      for (final p in all)
        if (q.isEmpty || p.name.toLowerCase().contains(q)) p,
    ];
    final ids = [
      for (final id in _ids)
        if (data.placeById(id) != null) id,
    ];

    // 予定か行った日 (タグは頭のアイコンと札で出す)
    List<String> details(Place p) => [
      ?placeStatusText(l, visits[p.id] ?? PlaceVisit.none, today),
    ];

    Widget row({
      required Key key,
      required Widget leading,
      required String title,
      String? tag,
      List<String> subtitles = const [],
      required Widget trailing,
      required VoidCallback onTap,
      bool accent = false,
    }) => InkWell(
      key: key,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 12),
        child: Row(
          children: [
            // 頭のアイコンは、行きたい場所の一覧と同じ角丸の四角 (2026-12-16)
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: accent ? scheme.primary : null,
                    ),
                  ),
                  if (tag != null) ...[
                    const SizedBox(height: 4),
                    PlaceTagBadge(label: tag),
                  ],
                  // 空の文字は出さない (空の行が残ると、名前が上に寄って、行の真ん中に来ない)
                  for (final subtitle in subtitles)
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing,
          ],
        ),
      ),
    );

    final rows = <Widget>[
      if (widget.fromMap)
        row(
          key: const Key('place.pick.map'),
          leading: const IconTile(icon: Icons.add_location_alt_outlined),
          title: l.memoryPlaceFromMap,
          subtitles: [l.memoryPlaceFromMapHint],
          accent: true,
          trailing: Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          onTap: () => Navigator.of(context).pop(_FromMap(ids)),
        ),
      for (final p in shown)
        row(
          key: Key('place.pick.${p.id}'),
          leading: PlaceTagTile(tag: p.tag),
          title: p.name,
          tag: p.tag == null ? null : placeTagLabel(l, p.tag!),
          subtitles: details(p),
          trailing: Icon(
            ids.contains(p.id)
                ? Icons.check_circle
                : Icons.radio_button_unchecked,
            color: ids.contains(p.id) ? scheme.primary : scheme.outline,
          ),
          onTap: () => _toggle(p.id),
        ),
    ];

    final height = MediaQuery.sizeOf(context).height;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: height * 0.85),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            16 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l.placePickTitle,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Transform.translate(
                    offset: const Offset(12, 0),
                    child: IconButton(
                      key: const Key('place.pick.close'),
                      tooltip: l.commonCloseTooltip,
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
              if (all.length >= _searchFrom) ...[
                const SizedBox(height: 4),
                TextField(
                  key: const Key('place.pick.search'),
                  decoration: InputDecoration(
                    hintText: l.placePickSearchHint,
                    prefixIcon: const Icon(Icons.search),
                    floatingLabelBehavior: FloatingLabelBehavior.never,
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ],
              const SizedBox(height: 8),
              if (rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    all.isEmpty ? l.placePickEmpty : l.placePickNoMatch,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                // カードにのせず、シートの面の上に区切りの線で並べる
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: rows.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, i) => rows[i],
                  ),
                ),
              const SizedBox(height: 12),
              FilledButton(
                key: const Key('place.pick.done'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () => Navigator.of(context).pop(_Picked(ids)),
                child: Text(l.placePickDone(ids.length)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
