import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n.dart';

/// 誕生日・付き合った日・記念日の日付を選ぶ下からのシート。年・月・日を回して選ぶ
/// (何十年も前の日を、月の表を何度もめくらずに選べるように)。開始時刻のシートと同じ形。
/// 選んだ日、やめたら null。
Future<DateTime?> pickDateWheel(
  BuildContext context, {
  required String title,
  required DateTime initial,
  required DateTime first,
  required DateTime last,
}) => showModalBottomSheet<DateTime>(
  context: context,
  isScrollControlled: true,
  builder: (_) => _DateWheelSheet(
    title: title,
    initial: _clamp(_dateOnly(initial), _dateOnly(first), _dateOnly(last)),
    first: _dateOnly(first),
    last: _dateOnly(last),
  ),
);

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime _clamp(DateTime d, DateTime first, DateTime last) =>
    d.isBefore(first) ? first : (d.isAfter(last) ? last : d);

class _DateWheelSheet extends StatefulWidget {
  const _DateWheelSheet({
    required this.title,
    required this.initial,
    required this.first,
    required this.last,
  });

  final String title;
  final DateTime initial;
  final DateTime first;
  final DateTime last;

  @override
  State<_DateWheelSheet> createState() => _DateWheelSheetState();
}

class _DateWheelSheetState extends State<_DateWheelSheet> {
  late DateTime _date = widget.initial;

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
                child: CupertinoDatePicker(
                  key: const Key('date.wheel'),
                  mode: CupertinoDatePickerMode.date,
                  initialDateTime: widget.initial,
                  minimumDate: widget.first,
                  maximumDate: widget.last,
                  onDateTimeChanged: (d) => _date = _dateOnly(d),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton(
                key: const Key('date.done'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () => Navigator.of(context).pop(_date),
                child: Text(l.dateWheelDone),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
