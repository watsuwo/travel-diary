import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/planning.dart';
import '../state/app_controller.dart';
import 'l10n.dart';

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
    final places = rankPlaces(data.places, data.pair);
    // 消された場所を選んだままなら、選んでいないことにする
    final selected = places.any((p) => p.id == value) ? value : null;
    return DropdownButtonFormField<String?>(
      initialValue: selected,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.place_outlined),
      ),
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
/// 選んだ場所は札で並べ、「場所を追加」で一覧から足す。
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

  Future<void> _add(BuildContext context, List<Place> candidates) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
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
    if (picked != null) onChanged([...value, picked]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final l = context.l10n;
    final all = rankPlaces(data.places, data.pair);
    // 消された場所は、選んでいないことにする
    final selected = [for (final id in value) ?data.placeById(id)];
    final candidates = [
      for (final p in all)
        if (!selected.any((s) => s.id == p.id)) p,
    ];
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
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
          if (candidates.isNotEmpty)
            ActionChip(
              key: const Key('memory.place'),
              avatar: const Icon(Icons.add, size: 18),
              label: Text(l.memoryPlaceAdd),
              onPressed: () => _add(context, candidates),
            ),
        ],
      ),
    );
  }
}
