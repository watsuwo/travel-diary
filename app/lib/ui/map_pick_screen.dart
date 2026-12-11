import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/place_search.dart';
import '../domain/models.dart';
import '../state/app_controller.dart';
import 'l10n.dart';
import 'app_mark.dart';
import 'map_view.dart';

/// 地図の画面で決めた結果。[location] が null なら「位置を削除」を選んだ。
typedef MapPickResult = ({PlaceLocation? location, String? label});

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
/// 上の検索欄で、住所・駅・施設の名前から探せる (端末の住所検索。はじめは場所の名前を入れておく)。
/// 住所は手で入れず、ここで位置を決める (docs/DESIGN.md「03 保存シート」)。
/// Google の場所の検索 (Places API) は従量課金なので使わない (docs/PRODUCT.md「システム構成」)。
class MapPickScreen extends ConsumerStatefulWidget {
  const MapPickScreen({super.key, required this.name, this.initial});

  final String name;
  final PlaceLocation? initial;

  @override
  ConsumerState<MapPickScreen> createState() => _MapPickScreenState();
}

class _MapPickScreenState extends ConsumerState<MapPickScreen> {
  late PlaceLocation? _picked = widget.initial;
  String? _pickedLabel;
  late final _query = TextEditingController(text: widget.name);

  /// 地図を動かす先 (検索で選んだ位置)。
  PlaceLocation? _focus;

  /// 検索の結果。null なら、まだ探していない (または選び終えた)。
  List<PlaceSearchResult>? _results;
  var _searching = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final query = _query.text.trim();
    if (query.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => _searching = true);
    final results = await ref.read(placeSearchProvider)(
      query,
      Localizations.localeOf(context),
    );
    if (!mounted) return;
    setState(() {
      _searching = false;
      // 1 つだけなら、すぐそこにピンを立てる
      if (results.length == 1) {
        _choose(results.single);
      } else {
        _results = results;
      }
    });
  }

  void _choose(PlaceSearchResult r) {
    _picked = r.location;
    _pickedLabel = r.label;
    _focus = r.location;
    _results = null;
  }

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
      appBar: WaveAppBar(
        title: Text(l.mapPickTitle),
        actions: [
          if (widget.initial != null)
            TextButton(
              key: const Key('mapPick.clear'),
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              onPressed: () =>
                  Navigator.of(context)
                      .pop<MapPickResult>((location: null, label: null)),
              child: Text(l.mapPickClear),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: TextField(
              key: const Key('mapPick.search'),
              controller: _query,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(
                labelText: l.mapPickSearchLabel,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searching
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : IconButton(
                        key: const Key('mapPick.searchGo'),
                        tooltip: l.mapPickSearchTooltip,
                        icon: const Icon(Icons.arrow_forward),
                        onPressed: _search,
                      ),
              ),
            ),
          ),
          if (_results case final results?)
            results.isEmpty
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Text(
                      l.mapPickSearchEmpty,
                      key: const Key('mapPick.searchEmpty'),
                      // 見つからないのはエラーではないので、赤にせず補足の色で
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                // 候補は、地の上に区切りの線で並べる
                : ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 240),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: results.length,
                      separatorBuilder: (_, _) =>
                          const Divider(indent: 16, endIndent: 16),
                      itemBuilder: (context, i) => ListTile(
                        key: Key('mapPick.result.$i'),
                        leading: Icon(
                          Icons.place_outlined,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        title: Text(results[i].label),
                        onTap: () => setState(() => _choose(results[i])),
                      ),
                    ),
                  )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(
                l.mapPickHint(widget.name),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          Expanded(
            child: ref.watch(mapViewBuilderProvider)(
              MapViewConfig(
                pins: [
                  if (picked != null)
                    MapPin(id: 'picked', title: widget.name, location: picked),
                ],
                fallbackCenter: others.isEmpty ? null : others.last,
                focus: _focus,
                onMapTap: (loc) => setState(() {
                  _picked = loc;
                  _pickedLabel = null;
                }),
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
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: picked == null || picked == widget.initial
                ? null
                : () => Navigator.of(
                    context,
                  ).pop<MapPickResult>((location: picked, label: _pickedLabel)),
            child: Text(l.mapPickSave),
          ),
        ),
      ),
    );
  }
}
