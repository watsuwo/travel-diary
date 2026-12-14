// 07 予定の同期 (docs/DESIGN.md「07 予定の同期」)。同期する端末のカレンダーを選ぶ。この端末だけの設定。
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/device_calendar_source.dart';
import '../state/plan_sync_controller.dart';
import 'app_mark.dart';
import 'l10n.dart';
import 'section_heading.dart';

class PlanSyncScreen extends ConsumerStatefulWidget {
  const PlanSyncScreen({super.key});

  @override
  ConsumerState<PlanSyncScreen> createState() => _PlanSyncScreenState();
}

class _PlanSyncScreenState extends ConsumerState<PlanSyncScreen> {
  List<DeviceCalendarInfo>? _calendars;
  var _denied = false;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final sync = ref.read(planSyncProvider.notifier);
    try {
      if (!await sync.ensureAccess()) {
        if (mounted) setState(() => _denied = true);
        return;
      }
      final calendars = await sync.calendars();
      if (mounted) setState(() => _calendars = calendars);
    } on Exception {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _toggle(String id, bool on) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final ids = {...ref.read(planSyncProvider).calendarIds};
    on ? ids.add(id) : ids.remove(id);
    final added = await ref.read(planSyncProvider.notifier).setCalendars(ids);
    if (added > 0) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l.planImportDone(added))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final muted = TextStyle(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    final selected = ref.watch(planSyncProvider.select((s) => s.calendarIds));
    final calendars = _calendars;
    return Scaffold(
      appBar: WaveAppBar(title: Text(l.planSyncTitle)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(l.planSyncIntro, style: muted),
          ),
          if (_denied)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.planSyncDenied),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    key: const Key('planSync.openSettings'),
                    onPressed: () =>
                        ref.read(calendarSourceProvider).openSettings(),
                    child: Text(l.calendarSyncOpenSettings),
                  ),
                ],
              ),
            )
          else if (_failed)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(l.calendarPickFailed),
            )
          else if (calendars == null)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            SectionHeading(
              l.planSyncHeading,
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
            ),
            for (final c in calendars)
              CheckboxListTile(
                key: Key('planSync.${c.id}'),
                title: Text(c.name),
                secondary: Icon(
                  Icons.circle,
                  size: 14,
                  color:
                      calendarColor(c.colorHex) ??
                      Theme.of(context).colorScheme.outline,
                ),
                value: selected.contains(c.id),
                onChanged: (on) => _toggle(c.id, on ?? false),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Text(l.planSyncGoogleHint, style: muted),
            ),
          ],
        ],
      ),
    );
  }
}

/// "#RRGGBB" / "#AARRGGBB" の色。読めなければ null。
Color? calendarColor(String? hex) {
  final h = hex?.replaceFirst('#', '');
  if (h == null || (h.length != 6 && h.length != 8)) return null;
  final v = int.tryParse(h.length == 6 ? 'FF$h' : h, radix: 16);
  return v == null ? null : Color(v);
}
