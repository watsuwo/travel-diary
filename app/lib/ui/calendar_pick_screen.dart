import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/device_calendar_source.dart';
import '../state/calendar_sync_controller.dart';
import 'l10n.dart';
import 'app_mark.dart';

/// 空き日の提案に使う (予定ありの日を読む) 端末のカレンダーを選ぶ。
/// はじめは、自分で書き込めるカレンダーを選んでおく (祝日・誕生日などは選ばない)。
class CalendarPickScreen extends ConsumerStatefulWidget {
  const CalendarPickScreen({super.key});

  @override
  ConsumerState<CalendarPickScreen> createState() => _CalendarPickScreenState();
}

class _CalendarPickScreenState extends ConsumerState<CalendarPickScreen> {
  List<DeviceCalendarInfo>? _calendars;
  Set<String> _selected = {};
  var _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await ref.read(calendarSyncProvider.notifier).calendars();
      if (!mounted) return;
      setState(() {
        _calendars = r.calendars;
        _selected = {...r.selected};
      });
    } on Exception {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _toggle(String id, bool on) async {
    setState(() => on ? _selected.add(id) : _selected.remove(id));
    await ref.read(calendarSyncProvider.notifier).setCalendars({..._selected});
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final calendars = _calendars;
    return Scaffold(
      appBar: WaveAppBar(title: Text(l.calendarPickTitle)),
      body: _failed
          ? Center(child: Text(l.calendarPickFailed))
          : calendars == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Text(
                    l.calendarPickHint,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                for (final c in calendars)
                  CheckboxListTile(
                    key: Key('calendarPick.${c.id}'),
                    title: Text(c.name),
                    secondary: Icon(
                      Icons.circle,
                      size: 14,
                      color:
                          _color(c.colorHex) ??
                          Theme.of(context).colorScheme.outline,
                    ),
                    value: _selected.contains(c.id),
                    onChanged: (on) => _toggle(c.id, on ?? false),
                  ),
              ],
            ),
    );
  }

  /// "#RRGGBB" / "#AARRGGBB" の色。読めなければ null。
  static Color? _color(String? hex) {
    final h = hex?.replaceFirst('#', '');
    if (h == null || (h.length != 6 && h.length != 8)) return null;
    final v = int.tryParse(h.length == 6 ? 'FF$h' : h, radix: 16);
    return v == null ? null : Color(v);
  }
}
