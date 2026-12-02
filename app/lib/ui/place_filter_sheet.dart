import 'package:material_ui/material_ui.dart';

import '../domain/list_filters.dart';
import '../domain/models.dart';
import 'l10n.dart';
import 'list_filter_widgets.dart';

Future<PlaceFilter?> showPlaceFilterSheet(
  BuildContext context, {
  required List<Place> places,
  required PlaceFilter initial,
  required Map<String, String> people,
}) => showModalBottomSheet<PlaceFilter>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  constraints: BoxConstraints(
    maxHeight: MediaQuery.sizeOf(context).height * 0.85,
  ),
  builder: (_) =>
      _PlaceFilterSheet(places: places, initial: initial, people: people),
);

class _PlaceFilterSheet extends StatefulWidget {
  const _PlaceFilterSheet({
    required this.places,
    required this.initial,
    required this.people,
  });

  final List<Place> places;
  final PlaceFilter initial;
  final Map<String, String> people;

  @override
  State<_PlaceFilterSheet> createState() => _PlaceFilterSheetState();
}

class _PlaceFilterSheetState extends State<_PlaceFilterSheet> {
  late PlaceFilter draft = widget.initial;

  Set<T> _toggle<T>(Set<T> values, T value, bool on) =>
      on ? {...values, value} : ({...values}..remove(value));

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final matches = widget.places.where(draft.matcher(context)).length;
    // 地域を選ぶ前の候補: 検索語・タグ・保存した人を件数にも反映する。
    final base = draft.copyWith(areas: const {});
    final areas = areaGroups(widget.places.where(base.matcher(context)));
    // 選択中の地域は、別の条件で0件になってもここで外せるようにする。
    final counts = <AreaChoice, int>{
      for (final g in areas.groups) ...{
        AreaChoice(prefecture: g.prefecture): g.count,
        for (final city in g.cities)
          AreaChoice(prefecture: g.prefecture, city: city.city): city.count,
      },
      if (areas.noArea > 0) AreaChoice.none: areas.noArea,
    };
    for (final a in draft.areas) {
      counts.putIfAbsent(a, () => 0);
      if (a.city != null) {
        counts.putIfAbsent(AreaChoice(prefecture: a.prefecture), () => 0);
      }
    }
    Widget areaRow(AreaChoice area) {
      final count = counts[area] ?? 0;
      final parentSelected =
          area.city != null &&
          draft.areas.contains(AreaChoice(prefecture: area.prefecture));
      final selected = draft.areas.contains(area);
      final label =
          area.city ??
          (area.prefecture == null
              ? l.areaNone
              : l.areaWholePrefecture(area.prefecture!));
      return CheckboxListTile(
        contentPadding: EdgeInsets.only(
          left: area.city != null ? 24 : 0,
          right: 0,
        ),
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(label),
        secondary: Text(
          l.browseCommonResultCount(count),
          style: theme.textTheme.bodySmall,
        ),
        value: parentSelected || selected,
        onChanged: parentSelected || (count == 0 && !selected)
            ? null
            : (on) {
                final next = _toggle(draft.areas, area, on ?? false);
                if (on == true &&
                    area.city == null &&
                    area.prefecture != null) {
                  next.removeWhere(
                    (a) => a.prefecture == area.prefecture && a.city != null,
                  );
                }
                setState(() => draft = draft.copyWith(areas: next));
              },
      );
    }

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l.browseCommonFilter,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: l.commonCloseTooltip,
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                Text(l.filterTag, style: theme.textTheme.titleSmall),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final t in PlaceTag.values)
                      FilterChip(
                        label: Text(placeTagLabel(l, t)),
                        selected: draft.tags.contains(t),
                        onSelected: (on) => setState(
                          () => draft = draft.copyWith(
                            tags: _toggle(draft.tags, t, on),
                          ),
                        ),
                      ),
                    // タグを付けていない場所 (あとで分類したいものを探せる)
                    FilterChip(
                      key: const Key('sheet.tag.none'),
                      label: Text(l.filterTagNone),
                      selected: draft.untagged,
                      onSelected: (on) =>
                          setState(() => draft = draft.copyWith(untagged: on)),
                    ),
                  ],
                ),
                if (widget.people.length > 1) ...[
                  const SizedBox(height: 12),
                  Text(l.filterAddedBy, style: theme.textTheme.titleSmall),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final entry in widget.people.entries)
                        FilterChip(
                          label: Text(entry.value),
                          selected: draft.addedBy.contains(entry.key),
                          onSelected: (on) => setState(
                            () => draft = draft.copyWith(
                              addedBy: _toggle(draft.addedBy, entry.key, on),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                if (counts.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(l.filterArea, style: theme.textTheme.titleSmall),
                  for (final pref
                      in counts.keys
                          .map((a) => a.prefecture)
                          .whereType<String>()
                          .toSet())
                    ExpansionTile(
                      key: PageStorageKey(pref),
                      tilePadding: EdgeInsets.zero,
                      title: Text(pref),
                      initiallyExpanded: draft.areas.any(
                        (a) => a.prefecture == pref,
                      ),
                      children: [
                        areaRow(AreaChoice(prefecture: pref)),
                        for (final city in counts.keys.where(
                          (a) => a.prefecture == pref && a.city != null,
                        ))
                          areaRow(city),
                      ],
                    ),
                  if (counts.containsKey(AreaChoice.none))
                    areaRow(AreaChoice.none),
                ],
              ],
            ),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (matches == 0)
                  Text(l.placesNoMatch, textAlign: TextAlign.center),
                Row(
                  children: [
                    Flexible(
                      child: TextButton(
                        key: const Key('sheet.clear'),
                        onPressed:
                            draft.tags.isEmpty &&
                                !draft.untagged &&
                                draft.areas.isEmpty &&
                                draft.addedBy.isEmpty
                            ? null
                            : () => setState(
                                () => draft = PlaceFilter(query: draft.query),
                              ),
                        child: Text(l.filterClear),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        key: const Key('sheet.apply'),
                        onPressed: matches == 0
                            ? null
                            : () => Navigator.of(context).pop(draft),
                        child: Text(l.filterSheetShow(matches)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
