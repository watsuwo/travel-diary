import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/records.dart';
import '../state/app_controller.dart';
import 'app_mark.dart';
import 'empty_guide.dart';
import 'l10n.dart';
import 'memory_detail_screen.dart';
import 'plan_detail_screen.dart';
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

/// 画面の左右の余白。見出し・罫線・数はみな同じ左の線にそろえる。
const _edge = 20.0;

/// 細い罫線。箱 (カード) で囲まず、手帳の罫線で区切る。
BorderSide _rule(ColorScheme scheme) =>
    BorderSide(color: scheme.outlineVariant);

/// おでかけの記録 (docs/DESIGN.md の「09 おでかけの記録」)。行った都道府県を塗った地図・市区町村・数。
/// 年を選ぶと、その年の記録 (月ごとの数・はじめて行った都道府県) にする。
/// 箱やアイコンの面は使わず、地図を主役にして、あとは罫線と余白で並べる。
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final all = watchOutings(ref);
    final years = outingYears(all);
    // 選んでいた年のおでかけがなくなったら、これまでに戻す
    final year = years.contains(_year) ? _year : null;
    final r = outingRecord(all, year: year);
    final note = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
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
              padding: const EdgeInsets.only(bottom: 48),
              children: [
                _YearIndex(
                  years: years,
                  selected: year,
                  onChanged: (y) => setState(() => _year = y),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(_edge, 24, _edge, 0),
                  child: _MapPage(record: r, year: year),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(_edge, 28, _edge, 0),
                  child: _Ledger(record: r),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(_edge, 8, _edge, 0),
                  child: Text(l.recordHowCounted, style: note),
                ),
                _Rubric(title: l.recordCitiesTitle, count: '${r.cityCount}'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: _edge),
                  child: r.areas.isEmpty
                      ? Text(
                          l.recordAreasEmpty,
                          key: const Key('record.areas.empty'),
                          style: theme.textTheme.bodyMedium,
                        )
                      : _AreaTable(areas: r.areas, fresh: r.newPrefectureCodes),
                ),
                if (year != null) ...[
                  _Rubric(title: l.recordMonthsTitle),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: _edge),
                    child: _MonthDots(counts: r.monthCounts),
                  ),
                ],
                if (r.tags.isNotEmpty) ...[
                  _Rubric(title: l.recordTagsTitle),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: _edge),
                    child: _Tags(tags: r.tags),
                  ),
                ],
                _Rubric(
                  title: year == null ? l.recordAllYears : l.recordYear(year),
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

/// 年の索引。手帳の見出しの索引のように文字だけを並べ、選んだ年に下線を引く。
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget tab(int? year) {
      final on = selected == year;
      return Semantics(
        key: Key('record.year.${year ?? 'all'}'),
        button: true,
        selected: on,
        child: InkWell(
          onTap: () => onChanged(year),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            margin: const EdgeInsetsDirectional.only(end: 20),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: on ? scheme.onSurface : Colors.transparent,
                  width: 2,
                ),
              ),
            ),
            child: Text(
              year == null ? l.recordAllYears : l.recordYear(year),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                color: on ? scheme.onSurface : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(border: Border(bottom: _rule(scheme))),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: _edge - 4),
        child: Row(children: [tab(null), for (final y in years) tab(y)]),
      ),
    );
  }
}

/// 地図のページ。地図帳のように、海の余白 (左上) に行った数を、太平洋 (右下) に凡例を書く。
/// 文字を大きくして入らないときは、凡例を地図の下に出す。
class _MapPage extends StatelessWidget {
  const _MapPage({required this.record, required this.year});

  final OutingRecord record;
  final int? year;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final legend = _Legend(
      year: year,
      hasNew: record.newPrefectureCodes.isNotEmpty,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final cell = constraints.maxWidth / prefectureMapColumns;
        // 凡例は右下の海 (6 マス × 3 行) に入れる。文字を大きくしているときは地図の下に出す
        final legendInSea =
            MediaQuery.textScalerOf(context).scale(12) <= 13 && cell >= 20;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                PrefectureMap(
                  visited: record.prefectureCodes,
                  highlighted: record.newPrefectureCodes,
                ),
                // 日本海の余白 (左上の 7 マス × 4 行) に数を書く
                Positioned(
                  left: 0,
                  top: 0,
                  width: cell * 7,
                  height: cell * 4,
                  child: ExcludeSemantics(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.topStart,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.recordPrefecturesTitle,
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                '${record.prefectureCodes.length}',
                                key: const Key('record.prefectureCount'),
                                style: AppTheme.numerals(
                                  64,
                                  color: scheme.onSurface,
                                  height: 1,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '/ ${prefectures.length}',
                                style: AppTheme.numerals(
                                  22,
                                  color: scheme.onSurfaceVariant,
                                  weight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (legendInSea)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    width: cell * 6,
                    child: legend,
                  ),
              ],
            ),
            if (!legendInSea) ...[const SizedBox(height: 10), legend],
          ],
        );
      },
    );
  }
}

/// 47 都道府県のタイル地図。行っていないところは細い線の枠だけ (方眼のように)、
/// 行ったところを塗り、[highlighted] (その年にはじめて) には印を付ける。
/// 押せるものはない。読み上げは数だけにし、行ったところの名前は下の一覧で読む。
class PrefectureMap extends StatelessWidget {
  const PrefectureMap({
    super.key,
    required this.visited,
    this.highlighted = const {},
    this.semantics = true,
  });

  final Set<int> visited;
  final Set<int> highlighted;

  /// false なら読み上げない (入口の小さな地図。数は横の文で読む)。
  final bool semantics;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final map = AspectRatio(
      aspectRatio: prefectureMapColumns / prefectureMapRows,
      child: CustomPaint(
        painter: _PrefecturePainter(
          visited: visited,
          highlighted: highlighted,
          line: scheme.outlineVariant,
          filled: scheme.primary,
          fresh: scheme.tertiary,
          mark: scheme.surface,
        ),
      ),
    );
    if (!semantics) return ExcludeSemantics(child: map);
    return Semantics(
      key: const Key('record.map'),
      label: l.recordPrefecturesSemantics(visited.length),
      image: true,
      excludeSemantics: true,
      child: map,
    );
  }
}

class _PrefecturePainter extends CustomPainter {
  _PrefecturePainter({
    required this.visited,
    required this.highlighted,
    required this.line,
    required this.filled,
    required this.fresh,
    required this.mark,
  });

  final Set<int> visited;
  final Set<int> highlighted;
  final Color line;
  final Color filled;
  final Color fresh;
  final Color mark;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / prefectureMapColumns;
    final gap = (cell * .12).clamp(1.0, 3.0);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = cell < 10 ? .6 : 1
      ..color = line;
    final fill = Paint();
    for (final p in prefectures) {
      final rect = Rect.fromLTWH(
        p.col * cell + gap / 2,
        p.row * cell + gap / 2,
        cell - gap,
        cell - gap,
      );
      final r = RRect.fromRectAndRadius(rect, Radius.circular(cell * .1));
      final isNew = highlighted.contains(p.code);
      if (isNew || visited.contains(p.code)) {
        fill.color = isNew ? fresh : filled;
        canvas.drawRRect(r, fill);
      } else {
        canvas.drawRRect(r.deflate(stroke.strokeWidth / 2), stroke);
      }
      // その年にはじめての印 (色だけで伝えない)
      if (isNew) {
        canvas.drawCircle(rect.center, cell * .13, Paint()..color = mark);
      }
    }
  }

  @override
  bool shouldRepaint(_PrefecturePainter old) =>
      old.visited != visited ||
      old.highlighted != highlighted ||
      old.filled != filled ||
      old.line != line ||
      old.fresh != fresh;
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
          width: 12,
          height: 12,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
          child: dot
              ? Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    shape: BoxShape.circle,
                  ),
                )
              : null,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
    return ExcludeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          item(scheme.primary, false, l.recordLegendVisited),
          if (year case final y? when hasNew) ...[
            const SizedBox(height: 4),
            item(scheme.tertiary, true, l.recordLegendNew(y)),
          ],
        ],
      ),
    );
  }
}

/// おでかけ・日数・写真の 3 つの数。帳簿の 1 行のように、上下の罫線と縦の罫線で区切る。
/// 文字を大きくして横に入らないときは、1 つずつの行にする。
class _Ledger extends StatelessWidget {
  const _Ledger({required this.record});

  final OutingRecord record;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final items = [
      (
        'outings',
        l.recordOutingsLabel,
        record.outingCount,
        l.recordOutingsUnit,
      ),
      ('days', l.recordDaysLabel, record.dayCount, l.recordDaysUnit),
      ('photos', l.recordPhotosLabel, record.photoCount, l.recordPhotosUnit),
    ];
    final labelStyle = theme.textTheme.labelMedium?.copyWith(
      color: scheme.onSurfaceVariant,
      fontWeight: FontWeight.w700,
    );
    Widget figure(int count, String unit) => Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          '$count',
          style: AppTheme.numerals(34, color: scheme.onSurface, height: 1.05),
        ),
        if (unit.isNotEmpty) ...[
          const SizedBox(width: 2),
          Text(unit, style: theme.textTheme.bodySmall),
        ],
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide =
            constraints.maxWidth / 3 >
            MediaQuery.textScalerOf(context).scale(12) * 5 + 16;
        Widget cell(int i) {
          final (key, label, count, unit) = items[i];
          return Semantics(
            key: Key('record.stat.$key'),
            container: true,
            label: l.recordStatSemantics(label, count),
            excludeSemantics: true,
            child: wide
                ? Padding(
                    padding: EdgeInsetsDirectional.fromSTEB(
                      i == 0 ? 0 : 14,
                      10,
                      8,
                      10,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: labelStyle),
                        const SizedBox(height: 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: figure(count, unit),
                        ),
                      ],
                    ),
                  )
                : Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      border: i == 2 ? null : Border(bottom: _rule(scheme)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Expanded(child: Text(label, style: labelStyle)),
                        figure(count, unit),
                      ],
                    ),
                  ),
          );
        }

        return DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: _rule(scheme), bottom: _rule(scheme)),
          ),
          child: wide
              ? IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final i in [0, 1, 2]) ...[
                        if (i > 0)
                          VerticalDivider(
                            width: 1,
                            color: scheme.outlineVariant,
                          ),
                        Expanded(child: cell(i)),
                      ],
                    ],
                  ),
                )
              : Column(children: [cell(0), cell(1), cell(2)]),
        );
      },
    );
  }
}

/// 節の見出し。見出しの右に罫線を引き、数があれば罫線の先に書く。
class _Rubric extends StatelessWidget {
  const _Rubric({required this.title, this.count});

  final String title;
  final String? count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(_edge, 36, _edge, 8),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            // 見出しは長くても幅の 3/4 まで。残りに罫線を引く
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth * .75),
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: Divider(height: 1, color: scheme.outlineVariant)),
            if (count case final c?) ...[
              const SizedBox(width: 10),
              ExcludeSemantics(
                child: Text(
                  c,
                  style: AppTheme.numerals(20, color: scheme.onSurface),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 行った都道府県と市区町村の表。左の列に都道府県、右の列に市区町村。行の間は細い罫線だけ。
class _AreaTable extends StatelessWidget {
  const _AreaTable({required this.areas, required this.fresh});

  final List<AreaGroup> areas;
  final Set<int> fresh;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Table(
      columnWidths: const {0: IntrinsicColumnWidth(), 1: FlexColumnWidth()},
      defaultVerticalAlignment: TableCellVerticalAlignment.top,
      children: [
        for (final (i, a) in areas.indexed)
          TableRow(
            decoration: BoxDecoration(
              border: i == areas.length - 1
                  ? null
                  : Border(bottom: _rule(scheme)),
            ),
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(0, 10, 20, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      prefectureLabel(l, a),
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (a.prefecture case final p? when fresh.contains(p.code))
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: scheme.tertiary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            l.recordNewBadge,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.tertiary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  a.cities.join(l.listSeparator),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// 月ごとのおでかけの数。1 回を 1 つの点にして、月の上に積む (手帳の年間の欄に印を付けるように)。
/// 5 回を超える月は点の代わりに数を書く。読み上げは月ごと。
class _MonthDots extends StatelessWidget {
  const _MonthDots({required this.counts});

  final List<int> counts;

  static const _maxDots = 5;
  static const _dot = 7.0;
  static const _gap = 3.0;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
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
                    height: _maxDots * (_dot + _gap),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: count > _maxDots
                          ? [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '$count',
                                  style: AppTheme.numerals(
                                    18,
                                    color: scheme.primary,
                                  ),
                                ),
                              ),
                            ]
                          : [
                              for (var k = 0; k < count; k++)
                                Container(
                                  width: _dot,
                                  height: _dot,
                                  margin: const EdgeInsets.only(top: _gap),
                                  decoration: BoxDecoration(
                                    color: scheme.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(height: 1, color: scheme.outlineVariant),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${i + 1}',
                      style: AppTheme.numerals(
                        14,
                        color: count == 0
                            ? scheme.onSurfaceVariant
                            : scheme.onSurface,
                        weight: count == 0 ? FontWeight.w500 : FontWeight.w600,
                      ),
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

/// 行った場所の種類。アイコンは付けず、名前と回数を 1 つの文のように並べる。
class _Tags extends StatelessWidget {
  const _Tags({required this.tags});

  final List<(PlaceTag, int)> tags;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Wrap(
      spacing: 20,
      runSpacing: 6,
      children: [
        for (final (tag, count) in tags)
          // 1 つの文字列にして、入らなければ折り返す
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: placeTagLabel(l, tag)),
                const TextSpan(text: ' '),
                TextSpan(
                  text: l.recordTimes(count),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            style: theme.textTheme.bodyLarge,
          ),
      ],
    );
  }
}

/// 思い出か予定を開く行。思い出のタブと同じく、日付を左に数字の書体で書く。箱では囲まない。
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
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: _edge),
        padding: const EdgeInsets.symmetric(vertical: 12),
        constraints: const BoxConstraints(minHeight: 48),
        decoration: BoxDecoration(border: Border(bottom: _rule(scheme))),
        child: Row(
          children: [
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
                  const SizedBox(height: 4),
                  TicketDate(outing.date, size: 22, withYear: true),
                  const SizedBox(height: 2),
                  Text(
                    outing.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (note case final n?)
                    Text(
                      n,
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

/// 記録の画面への入口 (思い出のタブとホーム)。アイコンの代わりに、行ったところを塗った小さな地図を置く。
/// [year] があればその年の記録を開く。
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
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              SizedBox(
                width: 52,
                child: PrefectureMap(
                  visited: r.prefectureCodes,
                  semantics: false,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      year == null ? l.recordTitle : l.recordYearTitle(year!),
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w700,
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
      ),
    );
  }
}
