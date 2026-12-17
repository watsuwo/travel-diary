import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/records.dart';
import '../state/app_controller.dart';
import 'app_mark.dart';
import 'empty_guide.dart';
import 'format.dart';
import 'icon_tile.dart';
import 'l10n.dart';
import 'memory_detail_screen.dart';
import 'plan_detail_screen.dart';
import 'section_heading.dart';
import 'theme.dart';

/// 行ったおでかけ (思い出と、過ぎた予定)。
List<Outing> watchOutings(WidgetRef ref) {
  final data = ref.watch(appControllerProvider).requireValue;
  return outings(
    memories: data.memories,
    plans: data.plans,
    places: data.places,
    today: ref.watch(clockProvider)(),
  );
}

/// 都道府県の表示名 (英語では英語の名前)。
String prefectureLabel(AppLocalizations l, AreaGroup area) =>
    switch (area.prefecture) {
      final p? when l.localeName.startsWith('en') => p.nameEn,
      final p? => p.name,
      null => area.name,
    };

/// おでかけの記録 (docs/DESIGN.md の「09 おでかけの記録」)。行った都道府県を塗った地図・市区町村・数。
/// 年を選ぶと、その年の記録 (月ごとの数・はじめて行った都道府県) にする。
class RecordScreen extends ConsumerStatefulWidget {
  const RecordScreen({super.key, this.year});

  /// はじめに開く年。null ならこれまでのすべて。
  final int? year;

  @override
  ConsumerState<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends ConsumerState<RecordScreen> {
  late int? _year = widget.year;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final all = watchOutings(ref);
    final years = outingYears(all);
    // 選んでいた年のおでかけがなくなったら、これまでに戻す
    final year = years.contains(_year) ? _year : null;
    final r = outingRecord(all, year: year);
    return Scaffold(
      appBar: WaveAppBar(title: Text(l.recordTitle)),
      body: all.isEmpty
          ? EmptyGuide(
              key: const Key('record.empty'),
              pose: PairPose.map,
              title: l.recordEmpty,
              body: l.recordEmptyHint,
            )
          : ListView(
              key: const Key('record.list'),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
              children: [
                _YearChips(
                  years: years,
                  selected: year,
                  onChanged: (y) => setState(() => _year = y),
                ),
                const SizedBox(height: 16),
                _Stats(record: r),
                const SizedBox(height: 8),
                Text(
                  l.recordHowCounted,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                _CountHeading(
                  title: l.recordPrefecturesTitle,
                  count: '${r.prefectureCodes.length} / ${prefectures.length}',
                ),
                PrefectureMap(
                  visited: r.prefectureCodes,
                  highlighted: r.newPrefectureCodes,
                ),
                const SizedBox(height: 10),
                _Legend(year: year, hasNew: r.newPrefectureCodes.isNotEmpty),
                _CountHeading(
                  title: l.recordCitiesTitle,
                  count: '${r.cityCount}',
                ),
                if (r.areas.isEmpty)
                  Text(
                    l.recordAreasEmpty,
                    key: const Key('record.areas.empty'),
                    style: Theme.of(context).textTheme.bodyMedium,
                  )
                else
                  for (final a in r.areas)
                    _AreaRow(
                      area: a,
                      isNew:
                          a.prefecture != null &&
                          r.newPrefectureCodes.contains(a.prefecture!.code),
                    ),
                if (year != null) ...[
                  SectionHeading(l.recordMonthsTitle),
                  _MonthBars(counts: r.monthCounts),
                ],
                if (r.tags.isNotEmpty) ...[
                  SectionHeading(l.recordTagsTitle),
                  for (final (tag, count) in r.tags)
                    _TagRow(tag: tag, count: count),
                ],
                SectionHeading(
                  year == null ? l.recordAllYears : l.recordYear(year),
                ),
                if (r.first case final o?)
                  _OutingRow(
                    key: const Key('record.first'),
                    label: l.recordFirstOuting,
                    outing: o,
                  ),
                if (r.last case final o? when !identical(o, r.first))
                  _OutingRow(
                    key: const Key('record.last'),
                    label: l.recordLastOuting,
                    outing: o,
                  ),
                if (r.mostPhotos case final m?)
                  _OutingRow(
                    key: const Key('record.mostPhotos'),
                    label: l.recordMostPhotos,
                    outing: Outing(
                      date: m.date,
                      lastDay: m.lastDay,
                      places: const [],
                      memory: m,
                    ),
                    note: l.memoriesPhotoCount(m.photos.length),
                  ),
              ],
            ),
    );
  }
}

class _YearChips extends StatelessWidget {
  const _YearChips({
    required this.years,
    required this.selected,
    required this.onChanged,
  });

  final List<int> years;
  final int? selected;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    Widget chip(int? year) => Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: ChoiceChip(
        key: Key('record.year.${year ?? 'all'}'),
        label: Text(year == null ? l.recordAllYears : l.recordYear(year)),
        selected: selected == year,
        onSelected: (_) => onChanged(year),
      ),
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [chip(null), for (final y in years) chip(y)]),
    );
  }
}

/// おでかけ・日数・写真の 3 つの数。
class _Stats extends StatelessWidget {
  const _Stats({required this.record});

  final OutingRecord record;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget stat(String key, String label, int count) => Expanded(
      child: Semantics(
        key: Key('record.stat.$key'),
        container: true,
        label: l.recordStatSemantics(label, count),
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            border: Border.all(color: scheme.outlineVariant),
            borderRadius: BorderRadius.circular(AppTheme.radius),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  '$count',
                  style: AppTheme.numerals(34, color: scheme.onSurface),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        stat('outings', l.recordOutingsLabel, record.outingCount),
        const SizedBox(width: 8),
        stat('days', l.recordDaysLabel, record.dayCount),
        const SizedBox(width: 8),
        stat('photos', l.recordPhotosLabel, record.photoCount),
      ],
    );
  }
}

/// 節の見出しと、右に数 (数字の書体)。
class _CountHeading extends StatelessWidget {
  const _CountHeading({required this.title, required this.count});

  final String title;
  final String count;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Expanded(child: SectionHeading(title)),
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 24, 4, 8),
        child: ExcludeSemantics(
          child: Text(
            count,
            style: AppTheme.numerals(
              22,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ),
    ],
  );
}

/// 47 都道府県のタイル地図。行ったところを塗り、[highlighted] (その年にはじめて) には印を付ける。
/// 押せるものはない。読み上げは数だけにし、行ったところの名前は下の一覧で読む。
class PrefectureMap extends StatelessWidget {
  const PrefectureMap({
    super.key,
    required this.visited,
    this.highlighted = const {},
  });

  final Set<int> visited;
  final Set<int> highlighted;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      key: const Key('record.map'),
      label: l.recordPrefecturesSemantics(visited.length),
      image: true,
      excludeSemantics: true,
      child: AspectRatio(
        aspectRatio: prefectureMapColumns / prefectureMapRows,
        child: CustomPaint(
          painter: _PrefecturePainter(
            visited: visited,
            highlighted: highlighted,
            empty: scheme.surfaceContainerHighest,
            filled: scheme.primary,
            fresh: scheme.tertiary,
            mark: scheme.surface,
          ),
        ),
      ),
    );
  }
}

class _PrefecturePainter extends CustomPainter {
  _PrefecturePainter({
    required this.visited,
    required this.highlighted,
    required this.empty,
    required this.filled,
    required this.fresh,
    required this.mark,
  });

  final Set<int> visited;
  final Set<int> highlighted;
  final Color empty;
  final Color filled;
  final Color fresh;
  final Color mark;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 2.0;
    final cell = size.width / prefectureMapColumns;
    final paint = Paint();
    for (final p in prefectures) {
      final rect = Rect.fromLTWH(
        p.col * cell + gap / 2,
        p.row * cell + gap / 2,
        cell - gap,
        cell - gap,
      );
      final isNew = highlighted.contains(p.code);
      paint.color = isNew
          ? fresh
          : visited.contains(p.code)
          ? filled
          : empty;
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(cell * .18)),
        paint,
      );
      // その年にはじめての印 (色だけで伝えない)
      if (isNew) {
        canvas.drawCircle(rect.center, cell * .14, Paint()..color = mark);
      }
    }
  }

  @override
  bool shouldRepaint(_PrefecturePainter old) =>
      old.visited != visited ||
      old.highlighted != highlighted ||
      old.filled != filled ||
      old.empty != empty;
}

class _Legend extends StatelessWidget {
  const _Legend({required this.year, required this.hasNew});

  final int? year;
  final bool hasNew;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget item(Color color, bool dot, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
          child: dot
              ? Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    shape: BoxShape.circle,
                  ),
                )
              : null,
        ),
        const SizedBox(width: 6),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
    return ExcludeSemantics(
      child: Wrap(
        spacing: 16,
        runSpacing: 6,
        children: [
          item(scheme.primary, false, l.recordLegendVisited),
          if (year case final y? when hasNew)
            item(scheme.tertiary, true, l.recordLegendNew(y)),
        ],
      ),
    );
  }
}

/// 都道府県 1 つと、行った市区町村。
class _AreaRow extends StatelessWidget {
  const _AreaRow({required this.area, required this.isNew});

  final AreaGroup area;
  final bool isNew;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Text(
                      prefectureLabel(l, area),
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (isNew)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.tertiaryContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          l.recordNewBadge,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onTertiaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (area.cities.isNotEmpty)
                Text(
                  l.recordCityCount(area.cities.length),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          if (area.cities.isNotEmpty)
            Text(
              area.cities.join(l.listSeparator),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

/// 月ごとのおでかけの数。1 色の細い棒で、いちばん多い月にだけ数を添える。読み上げは月ごと。
class _MonthBars extends StatelessWidget {
  const _MonthBars({required this.counts});

  final List<int> counts;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final max = counts.fold(0, (a, b) => a > b ? a : b);
    const height = 72.0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (i, count) in counts.indexed)
          Expanded(
            child: Semantics(
              key: Key('record.month.${i + 1}'),
              container: true,
              label: l.recordMonthSemantics(i + 1, count),
              excludeSemantics: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 18,
                    child: count > 0 && count == max
                        ? Text(
                            '$count',
                            style: AppTheme.numerals(
                              14,
                              color: scheme.onSurface,
                            ),
                          )
                        : null,
                  ),
                  Container(
                    width: 14,
                    height: count == 0 || max == 0
                        ? 2
                        : (height * count / max).clamp(6.0, height),
                    decoration: BoxDecoration(
                      color: count == 0
                          ? scheme.outlineVariant
                          : scheme.primary,
                      borderRadius: count == 0
                          ? null
                          : const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${i + 1}',
                    style: AppTheme.numerals(
                      13,
                      color: scheme.onSurfaceVariant,
                      weight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _TagRow extends StatelessWidget {
  const _TagRow({required this.tag, required this.count});

  final PlaceTag tag;
  final int count;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            IconTile(icon: placeTagIcon(tag)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                placeTagLabel(l, tag),
                style: theme.textTheme.bodyLarge,
              ),
            ),
            Text(l.recordTimes(count), style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

/// 思い出か予定を開く行。
class _OutingRow extends StatelessWidget {
  const _OutingRow({
    super.key,
    required this.label,
    required this.outing,
    this.note,
  });

  final String label;
  final Outing outing;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => switch (outing) {
            Outing(memory: final m?) => MemoryDetailScreen(memoryId: m.id),
            Outing(plan: final p?) => PlanDetailScreen(planId: p.id),
            _ => const SizedBox.shrink(),
          },
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            IconTile(
              icon: outing.memory != null
                  ? Icons.photo_library_outlined
                  : Icons.event_available_outlined,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    outing.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    [
                      formatDateWithYear(l, outing.date),
                      ?note,
                    ].join(l.listSeparator),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

/// 記録の画面への入口の行 (思い出のタブとホーム)。[year] があればその年の記録を開く。
class RecordEntry extends ConsumerWidget {
  const RecordEntry({super.key, this.year, this.padding = EdgeInsets.zero});

  final int? year;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final r = outingRecord(watchOutings(ref), year: year);
    return InkWell(
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => RecordScreen(year: year))),
      child: Padding(
        padding: padding,
        child: Row(
          children: [
            const IconTile(icon: Icons.map_outlined),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    year == null ? l.recordTitle : l.recordYearTitle(year!),
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    year == null
                        ? l.recordEntrySummary(
                            r.prefectureCodes.length,
                            r.cityCount,
                          )
                        : l.recordYearSummary(
                            r.outingCount,
                            r.prefectureCodes.length,
                          ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
