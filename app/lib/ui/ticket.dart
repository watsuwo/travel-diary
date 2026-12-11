import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import 'format.dart';
import 'l10n.dart';
import 'theme.dart';

/// 予定・思い出・行き先の面。右側の補足は細い線で区切る。
class TicketFace extends StatelessWidget {
  const TicketFace({
    super.key,
    required this.child,
    this.stub,
    this.stubWidth = 92,
    this.padding = const EdgeInsets.fromLTRB(18, 16, 18, 16),
    this.onTap,
    this.onLongPress,
    this.semanticLabel,
  });

  final Widget child;

  /// 長押しで消す (確かめてから)。
  final VoidCallback? onLongPress;
  final Widget? stub;
  final double stubWidth;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final body = Material(
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: stub == null
            ? Padding(padding: padding, child: child)
            : IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Padding(padding: padding, child: child),
                    ),
                    SizedBox(
                      width: stubWidth,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          border: BorderDirectional(
                            start: BorderSide(color: scheme.outlineVariant),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: stub,
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
    // 読み上げの文を渡したら、中の部品 (札・日付・あと何日) は二重に読ませない
    return Semantics(
      label: semanticLabel,
      button: onTap != null,
      // 中の部品の読み上げを消すと、中の InkWell の「押す」も消えるので、ここでも押せるようにする
      onTap: semanticLabel != null ? onTap : null,
      // 長押しは読み上げでは届きにくいので、操作の一覧にも「削除」を出す
      customSemanticsActions: {
        CustomSemanticsAction(label: context.l10n.commonDeleteTooltip):
            ?onLongPress,
      },
      container: true,
      excludeSemantics: semanticLabel != null,
      child: body,
    );
  }
}

/// 切符の左上に付ける、淡いミントの小さな札 (「次のおでかけ」「行ったおでかけ」)。
class TicketLabel extends StatelessWidget {
  const TicketLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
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
  const TicketNumber(this.number, {super.key, this.color});

  final int number;
  final Color? color;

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
          color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
          height: 1,
        ).copyWith(letterSpacing: 0.8),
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
    this.highlight = false,
    this.withYear = false,
  });

  final DateTime date;
  final double size;
  final bool withYear;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final color = highlight
        ? AppTheme.mint
        : Theme.of(context).colorScheme.onSurface;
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
              style: highlight
                  ? TextStyle(
                      fontSize: size,
                      fontWeight: FontWeight.w900,
                      height: 1,
                      color: color,
                    )
                  : AppTheme.numerals(size, color: color, height: 1),
            ),
            const SizedBox(width: 6),
            Text(
              (highlight
                      ? DateFormat.E(l.localeName)
                      : DateFormat.EEEE(l.localeName))
                  .format(date),
              style: TextStyle(
                fontSize: highlight ? 18 : 13,
                fontWeight: highlight ? FontWeight.w700 : null,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// あと何日 (半券に縦に積む。ふつうはローズ)。
class TicketCountdown extends StatelessWidget {
  const TicketCountdown(this.days, {super.key, this.size = 60, this.color});

  final int days;
  final double size;

  /// 文字の色。決まっていない日 (ホームの空いている日の案) は薄い色にする。ないときはローズ。
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final color = this.color ?? Theme.of(context).colorScheme.tertiary;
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
