import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/device_calendar_source.dart';
import '../data/notification_service.dart';
import '../data/notification_settings_store.dart';
import '../state/notification_controller.dart';
import 'l10n.dart';

/// 設定の「通知」。種類ごとのオン・オフと、通知に中身を出すか (docs/DESIGN.md の「通知」)。
class NotificationSettingsScreen extends ConsumerStatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  ConsumerState<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends ConsumerState<NotificationSettingsScreen> {
  AppLifecycleListener? _lifecycle;

  @override
  void initState() {
    super.initState();
    // 端末の設定で許可を変えて戻ってきたら、読み直す
    _lifecycle = AppLifecycleListener(
      onResume: () =>
          ref.read(notificationsProvider.notifier).refreshPermission(),
    );
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  static String _label(AppLocalizations l, NotificationCategory c) =>
      switch (c) {
        NotificationCategory.partner => l.notificationsCategoryPartner,
        NotificationCategory.planReminder =>
          l.notificationsCategoryPlanReminder,
        NotificationCategory.makeMemory => l.notificationsCategoryMakeMemory,
        NotificationCategory.specialDays => l.notificationsCategorySpecialDays,
        NotificationCategory.questions => l.notificationsCategoryQuestions,
        NotificationCategory.weekendIdea => l.notificationsCategoryWeekendIdea,
        NotificationCategory.onThisDay => l.notificationsCategoryOnThisDay,
      };

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationsProvider);
    final ctrl = ref.read(notificationsProvider.notifier);
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.notificationsTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          if (state.permission == NotificationPermission.denied)
            _Banner(
              key: const Key('notifications.denied'),
              text: l.notificationsDenied,
              action: l.notificationsOpenSettings,
              // 端末の設定のこのアプリの画面 (通知のスイッチもここにある)
              onPressed: () => ref.read(calendarSourceProvider).openSettings(),
            )
          else if (state.permission == NotificationPermission.notDetermined)
            _Banner(
              key: const Key('notifications.notDetermined'),
              text: l.notificationsNotDetermined,
              action: l.notificationsEnable,
              onPressed: ctrl.requestPermission,
            ),
          // 種類ごとのスイッチと、通知の中身の出し方を、白いカードに分けてのせる
          Card(
            child: Column(
              children: [
                for (final c in NotificationCategory.values)
                  SwitchListTile(
                    key: Key('notifications.category.${c.name}'),
                    title: Text(_label(l, c)),
                    subtitle: c == NotificationCategory.partner
                        ? Text(l.notificationsCategoryPartnerDetail)
                        : null,
                    value: state.settings.isOn(c),
                    // 許可がないあいだも選べる (許可したら、選んだとおりに届く)
                    onChanged: (on) => ctrl.setCategory(c, on: on),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: SwitchListTile(
              key: const Key('notifications.showContent'),
              title: Text(l.notificationsShowContent),
              subtitle: Text(l.notificationsShowContentDetail),
              value: state.settings.showContent,
              onChanged: (on) => ctrl.setShowContent(on: on),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
            child: Text(
              l.notificationsQuietNote,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    super.key,
    required this.text,
    required this.action,
    required this.onPressed,
  });

  final String text;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(top: 8, bottom: 12),
    color: Theme.of(context).colorScheme.secondaryContainer,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(onPressed: onPressed, child: Text(action)),
          ),
        ],
      ),
    ),
  );
}
