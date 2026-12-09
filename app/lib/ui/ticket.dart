import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'format.dart';
import 'l10n.dart';
import 'theme.dart';

/// 切符の形の面。地紋 (斜めの細い線) の入った面に細い縁。
/// [stub] を渡すと、右に点線で区切った半券を付け、区切りの上下を丸く切り欠く。
/// [punched] は改札で鋏を入れた切り込み (行ったおでかけ)。上の縁を半円に欠く。
/// 決まりは docs/DESIGN.md の「形」の「切符」。
class TicketFace extends StatelessWidget {
  const TicketFace({
    super.key,
    required this.child,
    this.stub,
    this.stubWidth = 92,
    this.padding = const EdgeInsets.fromLTRB(18, 16, 18, 16),
    this.punched = false,
    this.onTap,
    this.semanticLabel,
  });

  final Widget child;
  final Widget? stub;
  final double stubWidth;
  final EdgeInsetsGeometry padding;
  final bool punched;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = TicketColors.of(context);
    final ground = Theme.of(context).colorScheme.surface;
    final body = CustomPaint(
      painter: _TicketPainter(
        colors: colors,
        ground: ground,
        stubWidth: stub == null ? null : stubWidth,
        punched: punched,
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Padding(padding: padding, child: child),
            ),
            if (stub != null)
              SizedBox(
                width: stubWidth,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Center(child: stub),
                ),
              ),
          ],
        ),
      ),
    );
    final tappable = onTap == null
        ? body
        : Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppTheme.radius),
              child: body,
            ),
          );
    // 読み上げの文を渡したら、中の部品 (札・日付・あと何日) は二重に読ませない
    return Semantics(
      label: semanticLabel,
      button: onTap != null,
      // 中の部品の読み上げを消すと、中の InkWell の「押す」も消えるので、ここでも押せるようにする
      onTap: semanticLabel != null ? onTap : null,
      container: true,
      excludeSemantics: semanticLabel != null,
      child: tappable,
    );
  }
}

class _TicketPainter extends CustomPainter {
  _TicketPainter({
    required this.colors,
    required this.ground,
    required this.stubWidth,
    required this.punched,
  });

  final TicketColors colors;
  final Color ground;
  final double? stubWidth;
  final bool punched;

  static const _notch = 10.0;

  Path _shape(Size size) {
    var path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(AppTheme.radius),
        ),
      );
    final x = stubWidth == null ? null : size.width - stubWidth!;
    if (x != null) {
      final cuts = Path()
        ..addOval(Rect.fromCircle(center: Offset(x, 0), radius: _notch))
        ..addOval(
          Rect.fromCircle(center: Offset(x, size.height), radius: _notch),
        );
      path = Path.combine(PathOperation.difference, path, cuts);
    }
    if (punched) {
      // 改札の鋏の切り込み: 上の縁を半円に欠く。右端は思い出の日付印を重ねるので、真ん中より少し右に
      final hole = Path()
        ..addOval(
          Rect.fromCircle(
            center: Offset((size.width - (stubWidth ?? 0)) * 0.55, 0),
            radius: 7,
          ),
        );
      path = Path.combine(PathOperation.difference, path, hole);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final shape = _shape(size);
    canvas.drawPath(shape, Paint()..color = colors.face);
    // 地紋: 45 度の細い線を 7 間隔で
    canvas.save();
    canvas.clipPath(shape);
    final line = Paint()
      ..color = colors.jimon
      ..strokeWidth = 1;
    for (var d = -size.height; d < size.width; d += 7) {
      canvas.drawLine(Offset(d, size.height), Offset(d + size.height, 0), line);
    }
    canvas.restore();
    canvas.drawPath(
      shape,
      Paint()
        ..color = colors.edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    final x = stubWidth == null ? null : size.width - stubWidth!;
    if (x != null) {
      final dash = Paint()
        ..color = colors.perforation
        ..strokeWidth = 2;
      for (var y = _notch + 4; y < size.height - _notch - 4; y += 8) {
        canvas.drawLine(
          Offset(x, y),
          Offset(x, math.min(y + 4, size.height)),
          dash,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_TicketPainter old) =>
      old.colors != colors ||
      old.ground != ground ||
      old.stubWidth != stubWidth ||
      old.punched != punched;
}

/// 切符の左上に付ける、枠で囲んだ小さな札 (「次のおでかけ」「行ったおでかけ」)。
class TicketLabel extends StatelessWidget {
  const TicketLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      decoration: BoxDecoration(border: Border.all(color: color)),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
          color: color,
        ),
      ),
    );
  }
}

/// 切符の通し番号 ("No.12")。思い出の切符の右上に、数字の書体で小さく刷る。
class TicketNumber extends StatelessWidget {
  const TicketNumber(this.number, {super.key});

  final int number;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Semantics(
      label: l.ticketNumberSemantics(number),
      excludeSemantics: true,
      child: Text(
        l.ticketNumber(number),
        style: AppTheme.numerals(
          16,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          height: 1,
        ).copyWith(letterSpacing: 0.8),
      ),
    );
  }
}

/// 思い出を残したときに、画面の真ん中で日付印を押す。上から押し下ろして少し沈み、止まったところで短く震わせる。
/// 動きはアプリでここだけにする (docs/DESIGN.md の「動き」)。動きを減らす設定のときは、震わせるだけ。
Future<void> pressDateStamp(
  BuildContext context, {
  required int number,
  String? place,
}) async {
  if (MediaQuery.disableAnimationsOf(context)) {
    unawaited(HapticFeedback.mediumImpact());
    return;
  }
  final overlay = Overlay.of(context, rootOverlay: true);
  final done = Completer<void>();
  final entry = OverlayEntry(
    builder: (_) =>
        _StampPress(number: number, place: place, onDone: done.complete),
  );
  overlay.insert(entry);
  await done.future;
  entry.remove();
}

class _StampPress extends StatefulWidget {
  const _StampPress({required this.number, this.place, required this.onDone});

  final int number;
  final String? place;
  final VoidCallback onDone;

  @override
  State<_StampPress> createState() => _StampPressState();
}

class _StampPressState extends State<_StampPress>
    with SingleTickerProviderStateMixin {
  // 0〜0.3 押し下ろす、0.3〜0.45 沈んで戻る、そのあとは見せておく
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late final _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.9,
        end: 0.94,
      ).chain(CurveTween(curve: Curves.easeIn)),
      weight: 30,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 0.94,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 15,
    ),
    TweenSequenceItem(tween: ConstantTween(1.0), weight: 55),
  ]).animate(_c);
  late final _ink = CurvedAnimation(
    parent: _c,
    curve: const Interval(0, 0.3, curve: Curves.easeIn),
  );
  late final _scrim = CurvedAnimation(
    parent: _c,
    curve: const Interval(0, 0.2),
  );
  var _hit = false;

  @override
  void initState() {
    super.initState();
    _c.addListener(() {
      if (!_hit && _c.value >= 0.3) {
        _hit = true;
        HapticFeedback.mediumImpact();
      }
    });
    _c.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ground = Theme.of(context).colorScheme.surface;
    // 重ねる層には Material がないので、文字に下線が出ないよう透明の Material を敷く
    return IgnorePointer(
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, child) => ColoredBox(
            color: ground.withValues(alpha: 0.82 * _scrim.value),
            child: Center(
              child: Opacity(
                opacity: _ink.value,
                child: Transform.scale(scale: _scale.value, child: child),
              ),
            ),
          ),
          child: ExcludeSemantics(
            child: MediaQuery.withNoTextScaling(
              child: DateStamp(
                number: widget.number,
                place: widget.place,
                size: 168,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 切符の日付 ("12.6" を数字の書体で大きく、曜日を小さく)。
class TicketDate extends StatelessWidget {
  const TicketDate(
    this.date, {
    super.key,
    this.size = 30,
    this.withYear = false,
  });

  final DateTime date;
  final double size;
  final bool withYear;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final color = Theme.of(context).colorScheme.onSurface;
    final digits = withYear
        ? '${date.year}.${date.month}.${date.day}'
        : '${date.month}.${date.day}';
    return Semantics(
      label: withYear ? formatDateWithYear(l, date) : formatDate(l, date),
      excludeSemantics: true,
      // 文字を大きくしても切符の幅からはみ出さないよう、入らなければ縮める
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              digits,
              style: AppTheme.numerals(size, color: color, height: 1),
            ),
            const SizedBox(width: 6),
            Text(
              DateFormat.EEEE(l.localeName).format(date),
              style: TextStyle(fontSize: 13, color: color),
            ),
          ],
        ),
      ),
    );
  }
}

/// あと何日 (半券に縦に積む。ふつうは朱)。
class TicketCountdown extends StatelessWidget {
  const TicketCountdown(this.days, {super.key, this.size = 60, this.color});

  final int days;
  final double size;

  /// 文字の色。決まっていない日 (ホームの空いている日の案) は薄い色にする。ないときは朱。
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final color = this.color ?? TicketColors.of(context).stamp;
    const small = TextStyle(fontSize: 12, fontWeight: FontWeight.w700);
    if (days <= 1) {
      return Text(
        days == 0 ? l.relativeToday : l.relativeTomorrow,
        textAlign: TextAlign.center,
        style: small.copyWith(fontSize: 20, color: color),
      );
    }
    return Semantics(
      label: l.relativeInDays(days),
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l.daysLeftBefore, style: small.copyWith(color: color)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$days',
              style: AppTheme.numerals(size, color: color, height: 1),
            ),
          ),
          Text(l.daysLeftAfter, style: small.copyWith(color: color)),
        ],
      ),
    );
  }
}

/// 日付印。朱の丸に、上に行った場所、真ん中に 2 本の線で挟んだ通し番号 (No.6)。少し傾けて押す。
/// 行ったおでかけ (思い出) の印。決まりは docs/DESIGN.md の「形」の「日付印」。
/// 2026-12-10 に、前の「ふたりで」と日付をやめた。日付は切符に大きく出ていて、ふたりで行くのは当たり前なので、
/// 印に書いても何も伝わらなかった。通し番号は切符の右上から印に移した (同じものを 2 か所に出さない)。
class DateStamp extends StatelessWidget {
  const DateStamp({
    super.key,
    required this.number,
    this.place,
    this.size = 104,
    this.angle = -0.21,
  });

  /// 思い出の通し番号 (`memoryNumber`)。
  final int number;
  final String? place;
  final double size;

  /// 傾き (ラジアン)。
  final double angle;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final color = TicketColors.of(context).stamp.withValues(alpha: 0.92);
    final label = place == null || place!.isEmpty
        ? null
        // 8 文字までは縮めて入れる (「江の島の水族館」が切れないように)。それより長ければ切る
        : (place!.length > 8 ? '${place!.substring(0, 8)}…' : place!);
    return Semantics(
      label: [?label, l.ticketNumberSemantics(number)].join(l.listSeparator),
      excludeSemantics: true,
      child: Transform.rotate(
        angle: angle,
        child: SizedBox.square(
          dimension: size,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 2.5),
            ),
            // 丸の中に収める。文字の大きさの設定では大きくしない (飾りの形なので)
            child: Padding(
              padding: EdgeInsets.all(size * 0.12),
              child: MediaQuery.withNoTextScaling(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (label != null) ...[
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: size * 0.11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1,
                            color: color,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                    ],
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          border: Border.symmetric(
                            horizontal: BorderSide(color: color, width: 1.5),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              l.ticketNumberPrefix,
                              style: AppTheme.numerals(
                                size * 0.15,
                                color: color,
                                height: 1,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Text(
                              '$number',
                              maxLines: 1,
                              style: AppTheme.numerals(
                                size * 0.3,
                                color: color,
                                height: 1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 一覧の行の左に置く日付 ("12.19" と曜日)。
/// 数字の幅は、いちばん長い日付 ("12.28" など) に合わせて行ごとに同じにし、曜日の位置をそろえる
/// (前は「12.2 水」と「12.12 土」で曜日がずれた)。
/// 列の幅 [width] は、文字を大きくしたら 1.5 倍まで広げる (広げても入らなければ縮める)。
class ListDate extends StatelessWidget {
  const ListDate(this.date, {super.key, this.width = 66});

  final DateTime date;
  final double width;

  /// 文字の大きさに合わせた列の幅。
  static double columnWidth(BuildContext context, [double width = 66]) =>
      width * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);

  static final _style = AppTheme.numerals(22);

  /// 数字の欄の幅。文字の大きさの設定ごとに測る。
  static double digitsWidth(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    var widest = 0.0;
    for (final sample in const ['12.28', '10.30', '11.11', '12.08']) {
      final painter = TextPainter(
        text: TextSpan(text: sample, style: _style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    return widest.ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: formatDate(l, date),
      excludeSemantics: true,
      child: SizedBox(
        width: columnWidth(context, width),
        // 入らなければ全体を縮める (文字を大きくしたとき)
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              SizedBox(
                width: digitsWidth(context),
                child: Text(
                  '${date.month}.${date.day}',
                  maxLines: 1,
                  softWrap: false,
                  style: _style.copyWith(color: scheme.onSurface),
                ),
              ),
              const SizedBox(width: 3),
              Text(
                DateFormat.E(l.localeName).format(date),
                maxLines: 1,
                softWrap: false,
                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 「あと 6 日」(数字だけ数字の書体で大きく)。
class DaysLeft extends StatelessWidget {
  const DaysLeft(this.days, {super.key});

  final int days;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final small = TextStyle(fontSize: 12, color: scheme.onSurfaceVariant);
    if (days <= 1) {
      return Text(
        days == 0
            ? l.relativeToday
            : days == 1
            ? l.relativeTomorrow
            : l.relativeInDays(days),
        style: small.copyWith(
          fontWeight: FontWeight.w700,
          color: days <= 1 ? scheme.tertiary : scheme.onSurface,
        ),
      );
    }
    return Semantics(
      label: l.relativeInDays(days),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(l.daysLeftBefore, style: small),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              '$days',
              style: AppTheme.numerals(18, color: scheme.onSurface),
            ),
          ),
          Text(l.daysLeftAfter, style: small),
        ],
      ),
    );
  }
}
