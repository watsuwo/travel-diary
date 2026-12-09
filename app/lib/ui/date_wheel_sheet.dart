import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n.dart';

/// 誕生日・付き合った日・記念日の日付を選ぶ下からのシート。年・月・日を回して選ぶ
/// (何十年も前の日を、月の表を何度もめくらずに選べるように)。開始時刻のシートと同じ形。
/// 選んだ日、やめたら null。
///
/// [mustTurn] なら、ホイールを回すまで「完了」を押せない。まだ入っていない誕生日のように、
/// [initial] が仮の日 (今日の 25 年前など) のときに使う (開いてすぐ「完了」を押すと、仮の日が入ってしまうので)。
Future<DateTime?> pickDateWheel(
  BuildContext context, {
  required String title,
  required DateTime initial,
  required DateTime first,
  required DateTime last,
  bool mustTurn = false,
  bool monthOnly = false,
}) => showModalBottomSheet<DateTime>(
  context: context,
  isScrollControlled: true,
  builder: (_) => _DateWheelSheet(
    title: title,
    initial: _clamp(_dateOnly(initial), _dateOnly(first), _dateOnly(last)),
    first: _dateOnly(first),
    last: _dateOnly(last),
    mustTurn: mustTurn,
    monthOnly: monthOnly,
  ),
);

/// 回す欄 (年月日・時刻のホイール) の文字を、アプリの文字の色 (深い青緑) にする。
/// そのままだと iOS の標準の黒・白になり、まわりの青緑の文字から浮くため。
class WheelTheme extends StatelessWidget {
  const WheelTheme({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final base = CupertinoTheme.of(context);
    final color = Theme.of(context).colorScheme.onSurface;
    return CupertinoTheme(
      data: base.copyWith(
        textTheme: base.textTheme.copyWith(
          dateTimePickerTextStyle: base.textTheme.dateTimePickerTextStyle
              .copyWith(color: color),
        ),
      ),
      child: child,
    );
  }
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime _clamp(DateTime d, DateTime first, DateTime last) =>
    d.isBefore(first) ? first : (d.isAfter(last) ? last : d);

class _DateWheelSheet extends StatefulWidget {
  const _DateWheelSheet({
    required this.title,
    required this.initial,
    required this.first,
    required this.last,
    required this.mustTurn,
    required this.monthOnly,
  });

  final String title;
  final DateTime initial;
  final DateTime first;
  final DateTime last;
  final bool mustTurn;
  final bool monthOnly;

  @override
  State<_DateWheelSheet> createState() => _DateWheelSheetState();
}

class _DateWheelSheetState extends State<_DateWheelSheet> {
  late DateTime _date = widget.initial;
  var _turned = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    // 低い画面や大きい文字でもはみ出さないよう、中身は送れるようにする
    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Transform.translate(
                    offset: const Offset(12, 0),
                    child: IconButton(
                      key: const Key('date.close'),
                      tooltip: l.commonCloseTooltip,
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 200,
                child: WheelTheme(
                  child: CupertinoDatePicker(
                    key: const Key('date.wheel'),
                    mode: widget.monthOnly
                        ? CupertinoDatePickerMode.monthYear
                        : CupertinoDatePickerMode.date,
                    initialDateTime: widget.initial,
                    minimumDate: widget.first,
                    maximumDate: widget.last,
                    onDateTimeChanged: (d) {
                      _date = _dateOnly(d);
                      if (!_turned) setState(() => _turned = true);
                    },
                  ),
                ),
              ),
              // まだ回していない (仮の日が出ている) ときは、「この日にする」が押せない理由を書く
              if (widget.mustTurn && !_turned) ...[
                const SizedBox(height: 4),
                Text(
                  l.dateWheelTurnHint,
                  key: const Key('date.turnHint'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              FilledButton(
                key: const Key('date.done'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: widget.mustTurn && !_turned
                    ? null
                    : () => Navigator.of(context).pop(_date),
                child: Text(
                  widget.monthOnly ? l.diaryDateMonthDone : l.dateWheelDone,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
