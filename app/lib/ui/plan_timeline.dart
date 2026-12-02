import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/models.dart';
import '../state/app_controller.dart';
import 'l10n.dart';

/// 週末の案・案から作った予定の 3 か所のタイムライン (docs/DESIGN.md の「12 週末の案」)。
/// 点はテラコッタ (primary)、徒歩の区間は点線。場所の行を押すと、下からシートを開く。
class PlanTimeline extends ConsumerWidget {
  const PlanTimeline({super.key, required this.stops});

  final List<PlanStop> stops;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, stop) in stops.indexed) ...[
          if (stop.walkMinutes case final walk? when i > 0) _Walk(walk),
          _StopRow(
            key: Key('timeline.stop.$i'),
            stop: stop,
            onList: data.placeById(stop.placeId) != null,
            last: i == stops.length - 1,
          ),
        ],
      ],
    );
  }
}

const _timeWidth = 52.0;
const _railWidth = 24.0;

class _StopRow extends StatelessWidget {
  const _StopRow({
    super.key,
    required this.stop,
    required this.onList,
    required this.last,
  });

  final PlanStop stop;

  /// ペアの行きたい場所に入っている (名前のそばにハートを付ける)。
  final bool onList;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l = context.l10n;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => showStopSheet(context, stop),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: _timeWidth,
              child: Text(
                stop.startsAt,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            SizedBox(
              width: _railWidth,
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Center(
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 名前のそばに行きたい場所の印。印だけで押せない (読み上げは「行きたい場所」)
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: stop.name),
                        if (onList)
                          WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: Semantics(
                                label: l.weekendStopOnList,
                                child: ExcludeSemantics(
                                  child: Icon(
                                    Icons.favorite,
                                    size: 16,
                                    color: scheme.primary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: stop.isMain ? FontWeight.w700 : null,
                    ),
                  ),
                  if (stop.note case final note? when note.isNotEmpty)
                    Text(
                      note,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            // 押すと場所のシートが開く行だと分かる印 (すべての行に付ける)
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 1),
              child: Icon(
                Icons.chevron_right,
                size: 22,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 前の場所からの徒歩の区間 (点線と分数)。
class _Walk extends StatelessWidget {
  const _Walk(this.minutes);

  final int minutes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.outline;
    return Row(
      children: [
        const SizedBox(width: _timeWidth),
        SizedBox(
          width: _railWidth,
          height: 28,
          child: CustomPaint(painter: _DottedLine(color)),
        ),
        const SizedBox(width: 8),
        Text(
          context.l10n.weekendWalk(minutes),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _DottedLine extends CustomPainter {
  _DottedLine(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final x = size.width / 2 - 1;
    for (var y = 2.0; y + 3 <= size.height; y += 6) {
      canvas.drawRect(Rect.fromLTWH(x, y, 2, 3), paint);
    }
  }

  @override
  bool shouldRepaint(_DottedLine oldDelegate) => oldDelegate.color != color;
}

/// 場所のシート。分かっていることと、「地図で見る」「行きたい場所に保存」(まだ入っていなければ)。
Future<void> showStopSheet(BuildContext context, PlanStop stop) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => _StopSheet(stop: stop),
    );

class _StopSheet extends ConsumerWidget {
  const _StopSheet({required this.stop});

  final PlanStop stop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final data = ref.watch(appControllerProvider).requireValue;
    final at = stop.location;
    // 行きたい場所にもう入っているもの (案の材料になった場所・同じ名前で保存したもの) には、保存を出さない
    final saved =
        data.placeById(stop.placeId) != null ||
        data.places.any((p) => p.name == stop.name);
    final unpaired = data.pair?.isUnpaired ?? false;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(stop.name, style: theme.textTheme.titleLarge),
            if (stop.note case final note? when note.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(note),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const Key('stopSheet.map'),
                  icon: const Icon(Icons.map_outlined),
                  label: Text(l.placeOpenMap),
                  onPressed: () => launchUrl(
                    Uri.https('www.google.com', '/maps/search/', {
                      'api': '1',
                      'query': at == null ? stop.name : '${at.lat},${at.lng}',
                    }),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
                if (!saved && !unpaired)
                  FilledButton.icon(
                    key: const Key('stopSheet.save'),
                    icon: const Icon(Icons.favorite_border),
                    label: Text(l.weekendStopSave),
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      Navigator.of(context).pop();
                      await ref
                          .read(appControllerProvider.notifier)
                          .addPlace(
                            name: stop.name,
                            tag: PlaceTag.other,
                            location: at,
                          );
                      messenger.showSnackBar(
                        SnackBar(content: Text(l.weekendStopSaved)),
                      );
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
