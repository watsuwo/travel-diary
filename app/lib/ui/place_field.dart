import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/planning.dart';
import '../state/app_controller.dart';
import '../state/skipped_plans.dart';
import 'field_label.dart';
import 'format.dart';
import 'l10n.dart';
import 'text_input_dialog.dart';
import 'map_pick_screen.dart';

/// 行きたい場所から、いくつでも選ぶ欄 (選ばなくてもよい)。予定の「行きたい場所」と思い出の「行った場所」で使う。
/// 選んだ場所は札で並べ、「場所を追加」で選ぶシートを開く (チェックを付けて、まとめて選ぶ)。
/// [fromMap] なら、シートのいちばん上に「地図から選ぶ」を置き、一覧にない場所を地図にピンを立てて足せる
/// (思い出の「行った場所」。行きたい場所にも入る)。
class PlacesField extends ConsumerWidget {
  const PlacesField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.keyPrefix = 'memory',
    this.fromMap = false,
  });

  final String label;

  /// 選んでいる場所の id (選んだ順)。
  final List<String> value;
  final ValueChanged<List<String>> onChanged;

  /// テスト用のキーの頭 (`{keyPrefix}.place`・`{keyPrefix}.placeChip.{id}`)。
  final String keyPrefix;
  final bool fromMap;

  Future<void> _pick(BuildContext context, WidgetRef ref) async {
    final result = await showModalBottomSheet<_PickResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _PlacePickSheet(selected: value, fromMap: fromMap),
    );
    if (result == null || !context.mounted) return;
    switch (result) {
      case _Picked(:final ids):
        onChanged(ids);
      case _FromMap(:final ids):
        final added = await _addFromMap(context, ref);
        onChanged([...ids, ?added]);
    }
  }

  /// 地図でピンを立て、名前を付けて、行きたい場所として足す。足した場所の id (やめたら null)。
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
    final place = await ref
        .read(appControllerProvider.notifier)
        .addPlace(name: name.trim(), location: location);
    return place.id;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final l = context.l10n;
    // 消された場所は、選んでいないことにする
    final selected = [for (final id in value) ?data.placeById(id)];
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
/// 設定と同じ白いカードの行 (左にタグの丸いアイコン、名前とタグ・状態、右にチェック)、下に決定のボタン。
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
    final skipped = ref.watch(skippedPlanIdsProvider);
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

    String status(Place p) {
      final planned = upcomingPlanAt(data.plans, p.id, today);
      final visited = planned == null
          ? lastVisitAt(
              data.plans,
              data.memories,
              p.id,
              today,
              skipped: skipped,
            )
          : null;
      return [
        if (p.tag != null) placeTagLabel(l, p.tag!),
        if (planned != null)
          l.placeStatusPlanned(formatDate(l, planned.date))
        else if (visited != null)
          l.placeStatusVisited(formatDateNear(l, visited, today)),
      ].join(l.listSeparator);
    }

    Widget row({
      required Key key,
      required IconData icon,
      required String title,
      String? subtitle,
      required Widget trailing,
      required VoidCallback onTap,
      bool accent = false,
    }) => InkWell(
      key: key,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: scheme.secondaryContainer,
              child: Icon(icon, size: 20, color: scheme.primary),
            ),
            const SizedBox(width: 16),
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
                  // 空の文字は出さない (空の行が残ると、名前が上に寄って、アイコンの高さの真ん中に来ない)
                  if (subtitle != null && subtitle.isNotEmpty)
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
          icon: Icons.add_location_alt_outlined,
          title: l.memoryPlaceFromMap,
          subtitle: l.memoryPlaceFromMapHint,
          accent: true,
          trailing: Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          onTap: () => Navigator.of(context).pop(_FromMap(ids)),
        ),
      for (final p in shown)
        row(
          key: Key('place.pick.${p.id}'),
          icon: placeTagIcon(p.tag),
          title: p.name,
          subtitle: status(p),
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
                Flexible(
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      itemCount: rows.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, indent: 68),
                      itemBuilder: (_, i) => rows[i],
                    ),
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
