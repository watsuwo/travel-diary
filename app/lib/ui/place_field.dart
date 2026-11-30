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
