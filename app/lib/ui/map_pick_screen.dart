import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../state/app_controller.dart';
import 'l10n.dart';
import 'map_view.dart';

/// 地図の画面で決めた結果。[location] が null なら「位置を削除」を選んだ。
typedef MapPickResult = ({PlaceLocation? location});

/// 地図の画面を開いて、行きたい場所の位置を決めてもらう。やめたら null。
/// [name] は案内に出す場所の名前、[initial] は今の位置。
Future<MapPickResult?> pickLocationOnMap(
  BuildContext context, {
  required String name,
  PlaceLocation? initial,
}) => Navigator.of(context).push<MapPickResult>(
  MaterialPageRoute(
    builder: (_) => MapPickScreen(name: name, initial: initial),
  ),
);

/// 行きたい場所の地図の位置を決める。地図を押した所にピンを立て、「この位置にする」で決める。
/// 住所は手で入れず、ここで位置を決める (docs/DESIGN.md「03 保存シート」)。
/// 場所の検索 (Places API) は従量課金なので使わない (docs/PRODUCT.md「システム構成」)。
class MapPickScreen extends ConsumerStatefulWidget {
  const MapPickScreen({super.key, required this.name, this.initial});

  final String name;
  final PlaceLocation? initial;

  @override
  ConsumerState<MapPickScreen> createState() => _MapPickScreenState();
}

class _MapPickScreenState extends ConsumerState<MapPickScreen> {
  late PlaceLocation? _picked = widget.initial;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appControllerProvider).requireValue;
    final l = context.l10n;
    // まだ位置がなければ、ほかの場所の位置のあたりから始める (ふたりの行動範囲のことが多い)
    final others = [
      for (final p in data.places)
        if (p.location case final at? when at != widget.initial) at,
    ];
    final picked = _picked;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.mapPickTitle),
        actions: [
          if (widget.initial != null)
            TextButton(
              key: const Key('mapPick.clear'),
              onPressed: () =>
                  Navigator.of(context).pop<MapPickResult>((location: null)),
              child: Text(l.mapPickClear),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(l.mapPickHint(widget.name)),
          ),
          Expanded(
            child: ref.watch(mapViewBuilderProvider)(
              MapViewConfig(
                pins: [
                  if (picked != null)
                    MapPin(id: 'picked', title: widget.name, location: picked),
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
            onPressed: picked == null || picked == widget.initial
                ? null
                : () =>
                      Navigator.of(context)
                          .pop<MapPickResult>((location: picked)),
            child: Text(l.mapPickSave),
          ),
        ),
      ),
    );
  }
}
