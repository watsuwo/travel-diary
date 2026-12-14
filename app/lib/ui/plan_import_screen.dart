// 07 予定の取り込み (docs/DESIGN.md「07 予定の取り込み」)。端末のカレンダーか .ics のファイルを読み、
// 選んだ予定だけをふたりの予定に足す。読んだ予定は選ぶまで画面の中だけに持ち、どこにも保存しない。
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/calendar_file_picker.dart';
import '../data/device_calendar_source.dart';
import '../domain/models.dart';
import '../domain/plan_import.dart';
import '../state/app_controller.dart';
import 'app_mark.dart';
import 'format.dart';
import 'l10n.dart';
import 'save_action.dart';
import 'settings_row.dart';

/// 端末のカレンダーから読む範囲 (今日の前後の日数)。過ぎた予定は「過ぎた予定も表示」で出す。
const importRangeDays = 365;

/// 取り込み元を選ぶ画面。足したら、足した件数を返して閉じる。
class PlanImportScreen extends ConsumerStatefulWidget {
  const PlanImportScreen({super.key});

  @override
  ConsumerState<PlanImportScreen> createState() => _PlanImportScreenState();
}

class _PlanImportScreenState extends ConsumerState<PlanImportScreen> {
  var _loading = false;

  void _snack(String text, {SnackBarAction? action}) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text), action: action));

  Future<void> _fromDevice() async {
    final l = context.l10n;
    final source = ref.read(calendarSourceProvider);
    setState(() => _loading = true);
    try {
      if (!await source.hasAccess() && !await source.requestAccess()) {
        if (!mounted) return;
        _snack(
          l.calendarSyncDenied,
          action: SnackBarAction(
            label: l.calendarSyncOpenSettings,
            onPressed: source.openSettings,
          ),
        );
        return;
      }
      // 自分で書き込める・隠していないカレンダー (祝日・誕生日などは読まない)
      final ids = [
        for (final c in await source.calendars())
          if (c.selectedByDefault) c.id,
      ];
      final today = dateOnly(ref.read(clockProvider)());
      final events = await source.importEvents(
        DateTime(today.year, today.month, today.day - importRangeDays),
        DateTime(today.year, today.month, today.day + importRangeDays),
        calendarIds: ids,
      );
      if (!mounted) return;
      await _choose(events);
    } on Exception catch (e) {
      debugPrint('calendar import failed: $e');
      if (mounted) _snack(l.calendarPickFailed);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _fromFile() async {
    final l = context.l10n;
    setState(() => _loading = true);
    try {
      final text = await ref.read(calendarFilePickerProvider).pick();
      if (text == null || !mounted) return;
      final List<ExternalEvent> events;
      try {
        events = parseIcs(text);
      } on FormatException {
        _snack(l.planImportFileFailed);
        return;
      }
      await _choose(events);
    } on CalendarFileTooLarge {
      if (mounted) _snack(l.planImportFileTooLarge);
    } on Exception catch (e) {
      debugPrint('calendar file import failed: $e');
      if (mounted) _snack(l.planImportFileFailed);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _choose(List<ExternalEvent> events) async {
    // 前の知らせ (読めなかったなど) が、一覧の下の「追加」に重ならないように閉じる
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final added = await Navigator.of(context).push<int>(
      MaterialPageRoute(builder: (_) => PlanImportListScreen(events: events)),
    );
    if (added != null && mounted) Navigator.of(context).pop(added);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: WaveAppBar(title: Text(l.planImportTitle)),
      body: AbsorbPointer(
        absorbing: _loading,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              l.planImportIntro,
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            SettingsGroup([
              SettingsRow(
                key: const Key('planImport.device'),
                icon: Icons.calendar_month_outlined,
                title: l.planImportDevice,
                subtitle: l.planImportDeviceHint,
                onTap: _fromDevice,
              ),
              SettingsRow(
                key: const Key('planImport.file'),
                icon: Icons.upload_file_outlined,
                title: l.planImportFile,
                subtitle: l.planImportFileHint,
                onTap: _fromFile,
              ),
            ]),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
    );
  }
}

/// 読んだ予定から、足すものを選ぶ画面。足したら、足した件数を返して閉じる。
class PlanImportListScreen extends ConsumerStatefulWidget {
  const PlanImportListScreen({super.key, required this.events});

  final List<ExternalEvent> events;

  @override
  ConsumerState<PlanImportListScreen> createState() =>
      _PlanImportListScreenState();
}

class _PlanImportListScreenState extends ConsumerState<PlanImportListScreen> {
  var _showPast = false;
  final _selected = <String>{};
  var _saving = false;

  Future<void> _submit(List<ImportCandidate> shown) async {
    final events = [
      for (final c in shown)
        if (c.block == null && _selected.contains(c.event.id)) c.event,
    ];
    if (events.isEmpty) return;
    setState(() => _saving = true);
    final saved = await trySave(
      context,
      () => ref.read(appControllerProvider.notifier).importPlans(events),
    );
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop(events.length);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final today = dateOnly(ref.watch(clockProvider)());
    final plans = ref.watch(
      appControllerProvider.select((s) => s.value?.plans ?? const <Plan>[]),
    );
    final shown = importCandidates(
      widget.events,
      existing: plans,
      from: _showPast ? null : today,
    );
    final selectable = [
      for (final c in shown)
        if (c.block == null) c.event.id,
    ];
    final count = selectable.where(_selected.contains).length;
    final allSelected = count > 0 && count == selectable.length;

    String dates(ExternalEvent e) {
      String day(DateTime d) =>
          d.year == today.year ? formatDate(l, d) : formatDateWithYear(l, d);
      final range = e.dayCount > 1
          ? l.planDateRange(day(e.date), day(e.lastDay))
          : day(e.date);
      return e.startTime == null ? range : '$range ${e.startTime}';
    }

    return Scaffold(
      appBar: WaveAppBar(title: Text(l.planImportTitle)),
      body: Column(
        children: [
          SwitchListTile(
            key: const Key('planImport.showPast'),
            title: Text(l.planImportShowPast),
            value: _showPast,
            onChanged: (on) => setState(() => _showPast = on),
          ),
          if (selectable.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: TextButton(
                  key: const Key('planImport.selectAll'),
                  onPressed: () => setState(
                    () => allSelected
                        ? _selected.removeAll(selectable)
                        : _selected.addAll(selectable),
                  ),
                  child: Text(
                    allSelected
                        ? l.planImportSelectNone
                        : l.planImportSelectAll,
                  ),
                ),
              ),
            ),
          const Divider(height: 1),
          Expanded(
            child: shown.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        l.planImportEmpty,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    itemCount: shown.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final (:event, :block) = shown[i];
                      final reason = switch (block) {
                        ImportBlock.added => l.planImportAdded,
                        ImportBlock.tooLong => l.planImportTooLong,
                        null => null,
                      };
                      return CheckboxListTile(
                        key: Key('planImport.event.${event.id}'),
                        controlAffinity: ListTileControlAffinity.leading,
                        value: block == null && _selected.contains(event.id),
                        onChanged: block == null
                            ? (on) => setState(
                                () => on ?? false
                                    ? _selected.add(event.id)
                                    : _selected.remove(event.id),
                              )
                            : null,
                        title: Text(
                          event.title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          [
                            dates(event),
                            if (event.location.isNotEmpty) event.location,
                            ?reason,
                          ].join('\n'),
                        ),
                        isThreeLine:
                            event.location.isNotEmpty || reason != null,
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: FormSaveButton(
                key: const Key('planImport.submit'),
                label: l.planImportSubmit(count),
                onPressed: count == 0 || _saving ? null : () => _submit(shown),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
