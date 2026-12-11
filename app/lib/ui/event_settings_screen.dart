import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/event_service.dart';
import '../state/app_controller.dart';
import '../state/event_controller.dart';
import 'l10n.dart';
import 'app_mark.dart';
import 'section_heading.dart';

/// 13 イベントの設定。受け取る都道府県 (ペアで 1 つ) か、受け取らない (docs/DESIGN.md「イベント」)。
/// 選んだらすぐ保存する。設定の「イベント」と、ホームの「近くのイベントを受け取る」から開く。
class EventSettingsScreen extends ConsumerStatefulWidget {
  const EventSettingsScreen({super.key});

  @override
  ConsumerState<EventSettingsScreen> createState() =>
      _EventSettingsScreenState();
}

class _EventSettingsScreenState extends ConsumerState<EventSettingsScreen> {
  var _saving = false;

  Future<void> _choose(String? regionId) async {
    final service = ref.read(eventServiceProvider);
    final pair = ref.read(appControllerProvider).value?.pair;
    if (service == null || pair == null || regionId == pair.eventRegion) return;
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      await service.setRegion(pairId: pair.id, regionId: regionId);
      messenger.showSnackBar(SnackBar(content: Text(l.eventsRegionSaved)));
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(l.eventsRegionSaveFailed)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final current = ref.watch(
      appControllerProvider.select((s) => s.value?.pair?.eventRegion),
    );
    final regions = ref.watch(eventRegionsProvider);
    final small = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Scaffold(
      appBar: WaveAppBar(title: Text(l.eventsTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          SectionHeading(l.eventsRegion),
          switch (regions) {
            AsyncData(:final value) => RadioGroup<String?>(
              groupValue: current,
              onChanged: _saving ? (_) {} : _choose,
              child: Column(
                children: [
                  for (final r in value)
                    RadioListTile<String?>(
                      key: Key('eventSettings.region.${r.id}'),
                      value: r.id,
                      enabled: !_saving,
                      title: Text(r.labelFor(l.localeName)),
                    ),
                  RadioListTile<String?>(
                    key: const Key('eventSettings.off'),
                    value: null,
                    enabled: !_saving,
                    title: Text(l.eventsRegionOff),
                  ),
                ],
              ),
            ),
            AsyncError() => Padding(
              key: const Key('eventSettings.loadFailed'),
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.eventsRegionsLoadFailed),
                  TextButton(
                    onPressed: () => ref.invalidate(eventRegionsProvider),
                    child: Text(l.loadRetry),
                  ),
                ],
              ),
            ),
            _ => const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          },
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(
              '${l.eventsRegionNote}${l.eventsRegionMore}',
              style: small,
            ),
          ),
        ],
      ),
    );
  }
}
