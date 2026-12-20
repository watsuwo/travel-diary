// 記録の地図 (docs/DESIGN.md の「09 おでかけの記録」)。記録のタブの小さな地図を押すと開く。
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/records.dart';
import 'l10n.dart';
import 'map_view.dart';
import 'record_tab.dart';

/// 行った場所のピンを立てた全画面の地図。動かしたり広げたりできる。
/// ピンの吹き出しを押すと、1 回だけ行った場所はそのおでかけを開き、何回も行った場所はおでかけの一覧を下から出す。
class RecordMapScreen extends ConsumerWidget {
  const RecordMapScreen({super.key, required this.year});

  /// 出す年。null ならこれまでのすべて。
  final int? year;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final visits = outingRecord(watchOutings(ref), year: year).placesOnMap;
    return Scaffold(
      key: const Key('recordMap.screen'),
      appBar: AppBar(
        title: Text(
          year == null ? l.recordMapTitle : l.recordMapYearTitle(year!),
        ),
      ),
      body: ref.watch(mapViewBuilderProvider)(
        MapViewConfig(
          pins: placePins(l, visits),
          onPinTap: (id) {
            for (final v in visits) {
              if (v.place.id == id) _openVisits(context, v);
            }
          },
        ),
      ),
    );
  }
}

void _openVisits(BuildContext context, PlaceVisits visits) {
  if (visits.outings case [final only]) {
    openOuting(context, only);
    return;
  }
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      final l = context.l10n;
      final theme = Theme.of(context);
      return SafeArea(
        child: ListView(
          key: const Key('recordMap.sheet'),
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        visits.place.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    l.recordPlaceVisits(visits.outings.length),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            for (final o in visits.outings) OutingLine(outing: o),
          ],
        ),
      );
    },
  );
}
