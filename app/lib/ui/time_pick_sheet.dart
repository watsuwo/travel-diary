import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'date_wheel_sheet.dart' show WheelTheme;
import 'l10n.dart';
import 'theme.dart';

/// よく使う開始時刻。押すとすぐ決まる。
const quickStartTimes = ['10:00', '12:00', '15:00', '18:00', '19:00'];

/// 予定の開始時刻を選ぶ下からのシート。上によく使う時刻、下に 15 分きざみの回す欄。
/// 選んだ時刻 ("HH:mm")、やめたら null。
Future<String?> pickStartTime(BuildContext context, String? current) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _TimePickSheet(current: current),
    );

String _format(int hour, int minute) =>
    '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

class _TimePickSheet extends StatefulWidget {
  const _TimePickSheet({this.current});

  final String? current;

  @override
  State<_TimePickSheet> createState() => _TimePickSheetState();
}

class _TimePickSheetState extends State<_TimePickSheet> {
  late DateTime _time = _initial();

  /// いまの時刻から始める (なければ 12:00)。回す欄は 15 分きざみなので、分をそろえる。
  DateTime _initial() {
    final c = widget.current;
    final hour = c == null ? 12 : int.parse(c.substring(0, 2));
    final minute = c == null ? 0 : int.parse(c.substring(3));
    return DateTime(2000, 1, 1, hour, minute - minute % 15);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    // 低い画面や大きい文字でもはみ出さないよう、中身は送れるようにする
    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          // 見出しと閉じるボタンは、予定のシートと同じ形にそろえる
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l.planTimeLabel,
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  // 予定のシートの × と同じ位置 (右の端から 8) にそろえる
                  Transform.translate(
                    offset: const Offset(12, 0),
                    child: IconButton(
                      key: const Key('time.close'),
                      tooltip: l.commonCloseTooltip,
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in quickStartTimes)
                    ActionChip(
                      key: Key('time.quick.$t'),
                      // 時刻は数字の書体で (切符の印字のように)
                      label: Text(
                        t,
                        style: AppTheme.numerals(
                          18,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop(t),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 180,
                child: WheelTheme(
                  child: CupertinoDatePicker(
                    key: const Key('time.wheel'),
                    mode: CupertinoDatePickerMode.time,
                    use24hFormat: true,
                    minuteInterval: 15,
                    initialDateTime: _time,
                    onDateTimeChanged: (t) => _time = t,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton(
                key: const Key('time.done'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () =>
                    Navigator.of(context)
                        .pop(_format(_time.hour, _time.minute)),
                child: Text(l.planTimeDone),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
