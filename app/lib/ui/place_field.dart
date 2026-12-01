import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/planning.dart';
import '../state/app_controller.dart';
import 'field_label.dart';
import 'l10n.dart';
import 'text_input_dialog.dart';
import 'map_pick_screen.dart';

/// 行きたい場所から 1 つ選ぶ欄 (選ばなくてもよい)。予定と思い出のシートで使う。
/// 並びは行きたい場所の一覧と同じ。
class PlaceField extends ConsumerWidget {
  const PlaceField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;

  /// 選んでいる場所の id。選んでいなければ null。
  final String? value;
  final ValueChanged<Place?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final l = context.l10n;
    final places = rankPlaces(data.places);
    // 消された場所を選んだままなら、選んでいないことにする
    final selected = places.any((p) => p.id == value) ? value : null;
    return DropdownButtonFormField<String?>(
      initialValue: selected,
      isExpanded: true,
      decoration: InputDecoration(
        label: optionalLabel(context, label),
        prefixIcon: const Icon(Icons.place_outlined),
      ),
      // 選んでいないときは、値に見えないよう灰色の「場所を選ぶ」を出す (一覧の中では「選ばない」)
      selectedItemBuilder: (context) => [
        Text(
          l.planPlacePick,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        for (final p in places) Text(p.name, overflow: TextOverflow.ellipsis),
      ],
      items: [
        DropdownMenuItem(value: null, child: Text(l.planPlaceNone)),
        for (final p in places)
          DropdownMenuItem(
            value: p.id,
            child: Text(p.name, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (id) => onChanged(data.placeById(id)),
    );
  }
}

/// 行きたい場所から、いくつでも選ぶ欄 (選ばなくてもよい)。思い出の「行った場所」で使う。
/// 選んだ場所は札で並べ、「場所を追加」で一覧から足す。一覧にない場所は、いちばん上の「地図から選ぶ」で
/// 地図にピンを立て、名前を付けて足す (行きたい場所にも入り、思い出があるので「行った」になる)。
class PlacesField extends ConsumerWidget {
  const PlacesField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;

  /// 選んでいる場所の id (選んだ順)。
  final List<String> value;
  final ValueChanged<List<String>> onChanged;

  /// 「地図から選ぶ」を選んだしるし (場所の id とは重ならない)。
  static const _fromMap = '#map';

  Future<void> _add(
    BuildContext context,
    WidgetRef ref,
    List<Place> candidates,
  ) async {
    final l = context.l10n;
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              key: const Key('place.pick.map'),
              leading: Icon(
                Icons.add_location_alt_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: Text(l.memoryPlaceFromMap),
              subtitle: Text(l.memoryPlaceFromMapHint),
              onTap: () => Navigator.of(context).pop(_fromMap),
            ),
            if (candidates.isNotEmpty) const Divider(height: 1),
            for (final p in candidates)
              ListTile(
                key: Key('place.pick.${p.id}'),
                leading: Icon(placeTagIcon(p.tag)),
                title: Text(p.name, overflow: TextOverflow.ellipsis),
                onTap: () => Navigator.of(context).pop(p.id),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !context.mounted) return;
    if (picked != _fromMap) {
      onChanged([...value, picked]);
      return;
    }
    // 地図でピンを立て、名前を付けて、行きたい場所として足す
    final at = await pickLocationOnMap(
      context,
      name: l.savePlaceLocationThisPlace,
    );
    final location = at?.location;
    if (location == null || !context.mounted) return;
    final name = await showTextInputDialog(
      context,
      title: l.memoryPlaceNameTitle,
      label: l.savePlaceNameLabel,
      fieldKey: const Key('place.map.name'),
      submitKey: const Key('place.map.submit'),
    );
    if (name == null || name.trim().isEmpty) return;
    final place = await ref
        .read(appControllerProvider.notifier)
        .addPlace(name: name.trim(), tag: PlaceTag.outing, location: location);
    onChanged([...value, place.id]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final l = context.l10n;
    final all = rankPlaces(data.places);
    // 消された場所は、選んでいないことにする
    final selected = [for (final id in value) ?data.placeById(id)];
    final candidates = [
      for (final p in all)
        if (!selected.any((s) => s.id == p.id)) p,
    ];
    return InputDecorator(
      decoration: InputDecoration(
        label: optionalLabel(context, label),
        prefixIcon: const Icon(Icons.place_outlined),
      ),
      child: Wrap(
        spacing: 8,
        children: [
          for (final p in selected)
            InputChip(
              key: Key('memory.placeChip.${p.id}'),
              label: Text(p.name),
              deleteIcon: const Icon(Icons.close, size: 18),
              deleteButtonTooltipMessage: l.makeMemoryRemovePhoto,
              onDeleted: () => onChanged([
                for (final id in value)
                  if (id != p.id) id,
              ]),
            ),
          // 一覧にない場所も地図から足せるので、いつでも出す
          ActionChip(
            key: const Key('memory.place'),
            avatar: const Icon(Icons.add, size: 18),
            label: Text(l.memoryPlaceAdd),
            onPressed: () => _add(context, ref, candidates),
          ),
        ],
      ),
    );
  }
}
