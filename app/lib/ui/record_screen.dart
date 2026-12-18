import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/records.dart';
import '../state/app_controller.dart';
import 'app_mark.dart';
import 'empty_guide.dart';
import 'format.dart';
import 'l10n.dart';
import 'memory_detail_screen.dart';
import 'plan_detail_screen.dart';
import 'section_heading.dart';
import 'theme.dart';
import 'ticket.dart';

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
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: ListView(
                  key: const Key('record.list'),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                  children: [
                    _YearIndex(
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
                    const SizedBox(height: 24),
                    _MapPage(record: r, year: year),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
                      child: Wrap(
                        spacing: 12,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SectionHeading(
                            l.recordCitiesTitle,
                            padding: EdgeInsets.zero,
                          ),
                          _NumberText(l.recordCityCount(r.cityCount), size: 18),
                        ],
                      ),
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
                      _MonthRegister(counts: r.monthCounts),
                    ],
                    if (r.tags.isNotEmpty) ...[
                      SectionHeading(l.recordTagsTitle),
                      _TagNotes(tags: r.tags),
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
              ),
            ),
    );
  }
}

/// 手帳の索引。札の面を重ねず、選んだ年に下線を引く。
class _YearIndex extends StatelessWidget {
  const _YearIndex({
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
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final year in [null, ...years])
              Semantics(
                key: Key('record.year.${year ?? 'all'}'),
                container: true,
                selected: selected == year,
                button: true,
                label: year == null ? l.recordAllYears : l.recordYear(year),
                onTap: () => onChanged(year),
                excludeSemantics: true,
                child: TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(64, 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    foregroundColor: scheme.onSurface,
                    shape: const RoundedRectangleBorder(),
                    side: BorderSide.none,
                  ),
                  onPressed: () => onChanged(year),
                  child: Container(
                    padding: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          width: 3,
                          color: selected == year
                              ? scheme.secondaryContainer
                              : scheme.surface,
                        ),
                      ),
                    ),
                    child: Text(
                      year == null ? l.recordAllYears : l.recordYear(year),
                      style: TextStyle(
                        fontWeight: selected == year
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 数の単位や語順は翻訳に任せ、数字の部分だけ数字の書体にする。
class _NumberText extends StatelessWidget {
  const _NumberText(this.text, {this.size = 22, this.style});
  final String text;
  final double size;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final base = style ?? Theme.of(context).textTheme.bodyMedium!;
    final spans = <InlineSpan>[];
    var start = 0;
    for (final match in RegExp(r'[0-9]+').allMatches(text)) {
      spans.add(TextSpan(text: text.substring(start, match.start)));
      spans.add(TextSpan(text: match.group(0), style: AppTheme.numerals(size)));
      start = match.end;
    }
    spans.add(TextSpan(text: text.substring(start)));
    return Text.rich(TextSpan(style: base, children: spans));
  }
}

/// 同じ形のカードではなく、1 本の罫線に沿って記す。
class _Stats extends StatelessWidget {
  const _Stats({required this.record});
  final OutingRecord record;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    Widget stat(
      String key,
      String label,
      int count,
      String text,
      double size,
    ) => Semantics(
      key: Key('record.stat.$key'),
      container: true,
      label: l.recordStatSemantics(label, count),
      excludeSemantics: true,
      child: _NumberText(text, size: size, style: theme.textTheme.bodyMedium),
    );
    return Container(
      padding: const EdgeInsets.only(top: 4, bottom: 16),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Wrap(
        spacing: 20,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          stat(
            'outings',
            l.recordOutingsLabel,
            record.outingCount,
            l.recordOutingTotal(record.outingCount),
            32,
          ),
          stat(
            'days',
            l.recordDaysLabel,
            record.dayCount,
            l.recordDayTotal(record.dayCount),
            24,
          ),
          stat(
            'photos',
            l.recordPhotosLabel,
            record.photoCount,
            l.recordPhotoTotal(record.photoCount),
            24,
          ),
        ],
      ),
    );
  }
}

/// 地図の左上の余白に、訪問数を日付印のように置く。
class _MapPage extends StatelessWidget {
  const _MapPage({required this.record, required this.year});
  final OutingRecord record;
  final int? year;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stamp = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(
            context.l10n.recordPrefecturesTitle,
            style: theme.textTheme.titleSmall,
          ),
        ),
        const SizedBox(height: 8),
        ExcludeSemantics(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: theme.colorScheme.outlineVariant),
                bottom: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: Text(
              '${record.prefectureCodes.length} / ${prefectures.length}',
              style: AppTheme.numerals(42, color: theme.colorScheme.onSurface),
            ),
          ),
        ),
      ],
    );
    final map = PrefectureMap(
      visited: record.prefectureCodes,
      highlighted: record.newPrefectureCodes,
    );
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              if (largeText || constraints.maxWidth < 300) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [stamp, const SizedBox(height: 16), map],
                );
              }
              return Stack(
                children: [
                  map,
                  Positioned(top: 8, left: 0, right: 100, child: stamp),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          _Legend(year: year, hasNew: record.newPrefectureCodes.isNotEmpty),
        ],
      ),
    );
  }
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
      container: true,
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
        Flexible(child: Text(label, style: theme.textTheme.bodySmall)),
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

/// 年暦の記入欄。棒の長さではなく、各月の回数をそのまま読む。
class _MonthRegister extends StatelessWidget {
  const _MonthRegister({required this.counts});
  final List<int> counts;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = (constraints.maxWidth / (52 * scale)).floor().clamp(
          2,
          6,
        );
        Widget cell(int i) {
          final count = counts[i];
          return Expanded(
            child: Semantics(
              key: Key('record.month.${i + 1}'),
              container: true,
              label: l.recordMonthSemantics(i + 1, count),
              excludeSemantics: true,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: theme.colorScheme.outlineVariant),
                    left: i % columns == 0
                        ? BorderSide.none
                        : BorderSide(color: theme.colorScheme.outlineVariant),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _NumberText(
                      l.recordMonthLabel(i + 1),
                      size: 15,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _NumberText(
                      count == 0 ? '—' : l.recordTimes(count),
                      size: 22,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: count == 0
                            ? theme.colorScheme.onSurfaceVariant
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return Column(
          children: [
            for (var start = 0; start < counts.length; start += columns)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var offset = 0; offset < columns; offset++)
                      if (start + offset < counts.length)
                        cell(start + offset)
                      else
                        const Expanded(child: SizedBox.shrink()),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// 余白に書き添える種類と回数。アイコンの丸い面や全幅の行は作らない。
class _TagNotes extends StatelessWidget {
  const _TagNotes({required this.tags});
  final List<(PlaceTag, int)> tags;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 24,
    runSpacing: 16,
    children: [
      for (final (tag, count) in tags)
        MergeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: Icon(
                  placeTagIcon(tag),
                  size: 18,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: _NumberText(
                  '${placeTagLabel(context.l10n, tag)} ${context.l10n.recordTimes(count)}',
                  size: 20,
                ),
              ),
            ],
          ),
        ),
    ],
  );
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
    void open() => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => switch (outing) {
          Outing(memory: final m?) => MemoryDetailScreen(memoryId: m.id),
          Outing(plan: final p?) => PlanDetailScreen(planId: p.id),
          _ => const SizedBox.shrink(),
        },
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TicketFace(
        onTap: open,
        semanticLabel: [
          label,
          formatDateWithYear(l, outing.date),
          outing.title,
          ?note,
        ].join(l.listSeparator),
        stubWidth: 48,
        stub: Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            if (MediaQuery.textScalerOf(context).scale(14) > 20)
              _NumberText(formatDateWithYear(l, outing.date), size: 24)
            else
              TicketDate(outing.date, withYear: true, size: 26),
            const SizedBox(height: 4),
            Text(outing.title, style: theme.textTheme.titleMedium),
            if (note != null)
              Text(
                note!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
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
    return Padding(
      padding: padding,
      child: TicketFace(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        stubWidth: 48,
        stub: Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => RecordScreen(year: year)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Icon(
                    Icons.map_outlined,
                    size: 20,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    year == null ? l.recordTitle : l.recordYearTitle(year!),
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              year == null
                  ? l.recordEntrySummary(r.prefectureCodes.length, r.cityCount)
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
    );
  }
}
