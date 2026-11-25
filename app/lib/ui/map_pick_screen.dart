import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../state/app_controller.dart';
import 'l10n.dart';
import 'map_view.dart';

/// 行きたい場所の地図の位置を決める。地図を押した所にピンを立て、「この位置にする」で保存する。
/// 場所の検索 (Places API) は従量課金なので使わない (docs/PRODUCT.md「システム構成」)。
class MapPickScreen extends ConsumerStatefulWidget {
  const MapPickScreen({super.key, required this.placeId});

  final String placeId;

  @override
  ConsumerState<MapPickScreen> createState() => _MapPickScreenState();
}

class _MapPickScreenState extends ConsumerState<MapPickScreen> {
  PlaceLocation? _picked;
  var _initialized = false;

  Place? get _place => ref
      .read(appControllerProvider)
      .value
      ?.places
      .where((p) => p.id == widget.placeId)
      .firstOrNull;

  Future<void> _save({bool clear = false}) async {
    final place = _place;
    if (place == null) return;
    await ref
        .read(appControllerProvider.notifier)
        .updatePlace(
          place.copyWith(
            location: clear ? null : _picked,
            clearLocation: clear,
          ),
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appControllerProvider).requireValue;
    final place = data.places.where((p) => p.id == widget.placeId).firstOrNull;
    final l = context.l10n;
    if (place == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(l.placeDeleted)),
      );
    }
    if (!_initialized) {
      _initialized = true;
      _picked = place.location;
    }
    // まだ位置がなければ、ほかの場所の位置のあたりから始める (ふたりの行動範囲のことが多い)
    final others = [
      for (final p in data.places)
        if (p.location != null && p.id != place.id) p.location!,
    ];
    final picked = _picked;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.mapPickTitle),
        actions: [
          if (place.location != null)
            TextButton(
              key: const Key('mapPick.clear'),
              onPressed: () => _save(clear: true),
              child: Text(l.mapPickClear),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(l.mapPickHint(place.name)),
          ),
          Expanded(
            child: ref.watch(mapViewBuilderProvider)(
              MapViewConfig(
                pins: [
                  if (picked != null)
                    MapPin(id: place.id, title: place.name, location: picked),
                ],
                fallbackCenter: others.isEmpty ? null : others.last,
                onMapTap: (loc) => setState(() => _picked = loc),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            key: const Key('mapPick.save'),
            onPressed: picked == null || picked == place.location
                ? null
                : _save,
            child: Text(l.mapPickSave),
          ),
        ),
      ),
    );
  }
}
